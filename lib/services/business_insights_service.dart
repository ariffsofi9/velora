import 'dart:math' as forecast_math;
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'platform_journal_store.dart';
import 'profile_photo_processor.dart';
import 'workspace_session.dart';

const workspaceMenuClassifications = <String, String>{
  'coffee_series': "Coffee Series",
  'tea_series': "Tea Series",
  'matcha_series': "Matcha Series",
  'chocolate_series': "Chocolate Series",
  'other_beverages': "Other Beverages",
  'breakfast': "Breakfast",
  'appetizers_snacks': "Appetizers & Snacks",
  'soups': "Soups",
  'salads': "Salads",
  'sandwiches_burgers': "Sandwiches & Burgers",
  'main_courses': "Main Courses",
  'pasta_noodles': "Pasta & Noodles",
  'pizza': "Pizza",
  'side_dishes': "Side Dishes",
  'bakery_pastries': "Bakery & Pastries",
  'desserts': "Desserts",
  'kids_meals': "Kids' Meals",
  'combos': "Combos",
};

String? workspaceMenuClassificationCategory(Object? id) {
  if (!workspaceMenuClassifications.containsKey(id)) return null;
  return const {
        'coffee_series',
        'tea_series',
        'matcha_series',
        'chocolate_series',
        'other_beverages',
      }.contains(id)
      ? 'beverage'
      : 'food';
}

bool _validMenuClassification(Object? id, Object? category) =>
    id == null ||
    (workspaceMenuClassificationCategory(id) != null &&
        workspaceMenuClassificationCategory(id) == category);

typedef BusinessJson = Map<String, Object?>;

class BusinessInsightsFailure implements Exception {
  final String code;
  final bool outcomeUnknown;

  const BusinessInsightsFailure(this.code, {this.outcomeUnknown = false});

  @override
  String toString() => code;
}

class _DefinitiveSalesRejection extends BusinessInsightsFailure {
  const _DefinitiveSalesRejection(super.code);
}

/// Converts a decimal MYR amount without floating-point arithmetic.
int businessMoneySen(String input) {
  final value = input.trim();
  if (!RegExp(r'^\d{1,7}(?:\.\d{1,2})?$').hasMatch(value)) {
    throw const FormatException('Invalid MYR amount.');
  }
  final parts = value.split('.');
  final sen =
      int.parse(parts.first) * 100 +
      (parts.length == 2 ? int.parse(parts.last.padRight(2, '0')) : 0);
  if (sen > 100000000) {
    throw const FormatException('MYR amount exceeds limit.');
  }
  return sen;
}

String businessMoneyLabel(int sen) {
  final absolute = sen.abs();
  return '${sen < 0 ? '-' : ''}RM ${absolute ~/ 100}.'
      '${(absolute % 100).toString().padLeft(2, '0')}';
}

String newBusinessOperationKey() {
  final random = Random.secure();
  return base64Url
      .encode(List.generate(24, (_) => random.nextInt(256)))
      .replaceAll('=', '');
}

String malaysiaBusinessDate(DateTime now) {
  final local = now.toUtc().add(const Duration(hours: 8));
  return '${local.year.toString().padLeft(4, '0')}-'
      '${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')}';
}

({String start, String end}) datasetExportMonth(
  DateTime instant, {
  required bool previous,
}) {
  final today = malaysiaBusinessDate(instant);
  final date = DateTime.parse(today);
  String day(DateTime value) => value.toIso8601String().substring(0, 10);
  return (
    start: day(DateTime.utc(date.year, date.month - (previous ? 1 : 0))),
    end: previous ? day(DateTime.utc(date.year, date.month, 0)) : today,
  );
}

BusinessJson businessObject(Object? value) {
  if (value is! Map<String, dynamic>) {
    throw const FormatException('Invalid response object.');
  }
  return Map<String, Object?>.unmodifiable(value);
}

/// An injected transport. No production origin is enabled by default.
class BusinessInsightsTransport {
  final http.Client client;
  final Uri origin;
  final Future<String?> Function() freshToken;
  final void Function() requireCurrent;

  BusinessInsightsTransport({
    required this.client,
    required this.origin,
    required this.freshToken,
    required this.requireCurrent,
  }) {
    if (origin.scheme != 'https' ||
        origin.host.isEmpty ||
        origin.userInfo.isNotEmpty ||
        origin.hasQuery ||
        origin.hasFragment ||
        (origin.path.isNotEmpty && origin.path != '/')) {
      throw const FormatException('Invalid Worker origin.');
    }
  }

  static const routes = {
    '/ai/promotion',
    '/sales/record',
    '/sales/correct',
    '/sales/status',
    '/sales/activity',
    '/business-insights/read',
    '/workspace-menu/list',
    '/workspace-menu/get',
    '/workspace-menu/create',
    '/workspace-menu/update',
    '/workspace-menu/archive',
    '/workspace-menu/restore',
    '/workspace-menu/status',
    '/workspace-menu/photo-read',
    '/workspace-menu/photo-write',
    '/workspace-menu/photo-reconcile',
    '/dataset-export/read',
  };

  static const _definitiveRejections = {
    'invalid-argument': 400,
    'unauthenticated': 401,
    'permission-denied': 403,
    'not-found': 404,
    'failed-precondition': 409,
    'historical-period-conflict': 409,
    'historical-transaction-conflict': 409,
    'resource-exhausted': 429,
  };

  Future<BusinessJson> post(
    String route,
    BusinessJson body, {
    void Function()? requireEpisode,
    void Function()? beforeDispatch,
  }) async {
    if (!routes.contains(route)) {
      throw const BusinessInsightsFailure('invalid-route');
    }

    final photoWrite = route == '/workspace-menu/photo-write';
    // In the supported continuation contract, a digest-bearing issue is a
    // cache check. Fresh admission requires a separate issue without a digest.
    final promotionCacheCheck =
        body['action'] == 'issue' &&
        body['continuation'] == true &&
        body['cachedContext'] is String;
    final mutation =
        (route == '/ai/promotion' &&
            body['action'] != 'status' &&
            !promotionCacheCheck) ||
        route == '/sales/record' ||
        route == '/sales/correct' ||
        photoWrite ||
        route == '/workspace-menu/photo-reconcile' ||
        route == '/workspace-menu/create' ||
        route == '/workspace-menu/update' ||
        route == '/workspace-menu/archive' ||
        route == '/workspace-menu/restore';
    final encoded = jsonEncode(body);

    if (utf8.encode(encoded).length > (photoWrite ? 48 * 1024 : 8192)) {
      throw const BusinessInsightsFailure('too-large');
    }

    final abort = Completer<void>();
    var dispatched = false;
    var closed = false;

    void check() {
      if (closed) {
        throw const BusinessInsightsFailure('session');
      }
      requireCurrent();
      requireEpisode?.call();
    }

    Future<BusinessJson> send() async {
      check();
      final token = await freshToken();
      check();

      if (token == null || token.isEmpty) {
        throw const BusinessInsightsFailure('unauthenticated');
      }

      final request =
          http.AbortableRequest(
              'POST',
              origin.replace(path: route),
              abortTrigger: abort.future,
            )
            ..followRedirects = false
            ..maxRedirects = 0
            ..headers.addAll({
              'authorization': 'Bearer $token',
              'content-type': 'application/json',
            })
            ..body = encoded;

      beforeDispatch?.call();
      dispatched = true;
      final response = await client.send(request);
      final bytes = <int>[];

      final limit = route == '/business-insights/read' ? 2097152 : 65536;

      await for (final chunk in response.stream) {
        check();
        if (bytes.length + chunk.length > limit) {
          throw const FormatException('Response too large.');
        }
        bytes.addAll(chunk);
      }

      check();

      final type = response.headers['content-type']
          ?.split(';')
          .first
          .trim()
          .toLowerCase();

      if (type != 'application/json') {
        throw const FormatException('Invalid content type.');
      }

      final result = businessObject(jsonDecode(utf8.decode(bytes)));

      if (response.statusCode != 200) {
        final error = result['error'];
        final definitive =
            result.length == 1 &&
            _definitiveRejections[error] == response.statusCode;
        if (definitive) throw _DefinitiveSalesRejection(error as String);

        if (!mutation &&
            (response.statusCode == 408 ||
                response.statusCode == 502 ||
                response.statusCode == 503 ||
                response.statusCode == 504) &&
            error != 'data-loss') {
          throw const BusinessInsightsFailure('temporary-read-failure');
        }

        throw const FormatException('Unexpected HTTP response.');
      }

      if (result['schemaVersion'] != 1) {
        throw const FormatException('Invalid schema version.');
      }

      return result;
    }

    try {
      return await send().timeout(const Duration(seconds: 25));
    } on _DefinitiveSalesRejection {
      rethrow;
    } on BusinessInsightsFailure catch (failure) {
      throw BusinessInsightsFailure(
        failure.code,
        outcomeUnknown: failure.outcomeUnknown || (mutation && dispatched),
      );
    } on TimeoutException {
      throw BusinessInsightsFailure(
        'request-timeout',
        outcomeUnknown: mutation && dispatched,
      );
    } on http.ClientException {
      throw BusinessInsightsFailure(
        'network-failure',
        outcomeUnknown: mutation && dispatched,
      );
    } catch (_) {
      throw BusinessInsightsFailure(
        'request-failed',
        outcomeUnknown: mutation && dispatched,
      );
    } finally {
      closed = true;
      if (!abort.isCompleted) abort.complete();
    }
  }
}

/// A dedicated Sales slot, separate from inventory and recipe journals.
/// Only the successful initial atomic claim permits mutation dispatch.
class BusinessSalesJournal {
  final PlatformJournalStore store;
  final String projectId;
  final WorkspaceSession workspace;

  BusinessSalesJournal({
    required this.store,
    required this.projectId,
    required this.workspace,
  });

  static const _cleared = '{"cleared":true}';

  String _segment(String value) =>
      base64Url.encode(utf8.encode(value)).replaceAll('=', '');

  String get _slot =>
      'journal/1/${_segment(projectId)}/${_segment(workspace.uid)}'
      '/sales/${_segment(workspace.cafeId)}'
      '/${workspace.membershipGeneration}';

  Future<String> claim(String operation, BusinessJson original) async {
    if (!workspace.isActive) {
      throw const BusinessInsightsFailure('session');
    }

    if (operation != 'record' && operation != 'correct') {
      throw const FormatException('Invalid Sales operation.');
    }

    final payload = jsonEncode({'operation': operation, 'original': original});

    final digest = await store.sha256(payload);
    final record = jsonEncode({'hash': digest, 'payload': payload});

    if (utf8.encode(record).length > 16000) {
      throw const FormatException('Journal record too large.');
    }

    if (!workspace.isActive) {
      throw const BusinessInsightsFailure('session');
    }

    final claimed = await store.engine.transaction((tx) async {
      final previous = await tx.read(_slot);

      if (previous != null && previous != _cleared) {
        return false;
      }

      await tx.put(_slot, record);
      return true;
    });

    if (!claimed) {
      throw const BusinessInsightsFailure(
        'pending-operation',
        outcomeUnknown: true,
      );
    }

    return digest;
  }

  Future<({String hash, BusinessJson envelope})?> pending() async {
    final raw = await store.engine.transaction((tx) => tx.read(_slot));

    if (raw == null || raw == _cleared) return null;

    if (raw is! String) {
      throw const FormatException('Invalid journal record.');
    }

    final record = businessObject(jsonDecode(raw));
    final payload = record['payload'];
    final hash = record['hash'];

    if (payload is! String ||
        hash is! String ||
        await store.sha256(payload) != hash) {
      throw const FormatException('Journal integrity failure.');
    }

    final envelope = businessObject(jsonDecode(payload));
    final original = businessObject(envelope['original']);

    if (envelope.length != 2 ||
        !['record', 'correct'].contains(envelope['operation']) ||
        original['expectedCafeId'] != workspace.cafeId ||
        original['expectedMembershipGeneration'] !=
            workspace.membershipGeneration) {
      throw const FormatException('Journal scope mismatch.');
    }

    return (hash: hash, envelope: envelope);
  }

  Future<void> _clearResolved(String hash) async {
    await store.engine.transaction((tx) async {
      final raw = await tx.read(_slot);

      if (raw == null || raw == _cleared) return;

      final record = businessObject(jsonDecode(raw as String));

      if (record['hash'] == hash) {
        await tx.put(_slot, _cleared);
      }
    });
  }
}

/// Dedicated Workspace Menu recovery slot.
/// Separate from Sales, inventory and recipe operations.
/// Only a successful atomic claim may permit dispatch.
/// Unknown outcomes must remain pending until reconciled.
class WorkspaceMenuJournal {
  final PlatformJournalStore store;
  final String projectId;
  final WorkspaceSession workspace;
  final bool photos;

  WorkspaceMenuJournal({
    required this.store,
    required this.projectId,
    required this.workspace,
    this.photos = false,
  });

  static const _cleared = '{"cleared":true}';

  String _segment(String value) =>
      base64Url.encode(utf8.encode(value)).replaceAll('=', '');

  String get _slot =>
      'journal/1/${_segment(projectId)}/${_segment(workspace.uid)}'
      '/${photos ? 'workspace-menu-photo' : 'workspace-menu'}/${_segment(workspace.cafeId)}'
      '/${workspace.membershipGeneration}';

  bool _acceptsOperation(Object? operation) => photos
      ? operation == 'photo'
      : const {'create', 'update', 'archive', 'restore'}.contains(operation);

  Future<String> claim(String operation, BusinessJson original) async {
    if (!workspace.isActive) {
      throw const BusinessInsightsFailure('session');
    }

    if (!_acceptsOperation(operation)) {
      throw const FormatException('Invalid Menu operation.');
    }

    if (!workspace.isOwner ||
        original['expectedCafeId'] != workspace.cafeId ||
        original['expectedMembershipGeneration'] !=
            workspace.membershipGeneration) {
      throw const BusinessInsightsFailure('session');
    }

    final payload = jsonEncode({'operation': operation, 'original': original});

    final digest = await store.sha256(payload);
    final record = jsonEncode({'hash': digest, 'payload': payload});

    if (utf8.encode(record).length > 16000) {
      throw const FormatException('Journal record too large.');
    }

    if (!workspace.isActive) {
      throw const BusinessInsightsFailure('session');
    }

    final claimed = await store.engine.transaction((tx) async {
      final previous = await tx.read(_slot);

      if (previous != null && previous != _cleared) {
        return false;
      }

      await tx.put(_slot, record);
      return true;
    });

    if (!claimed) {
      throw const BusinessInsightsFailure(
        'pending-operation',
        outcomeUnknown: true,
      );
    }

    return digest;
  }

  Future<({String hash, BusinessJson envelope})?> pending() async {
    if (!workspace.isActive || !workspace.isOwner) {
      throw const BusinessInsightsFailure('session');
    }
    final raw = await store.engine.transaction((tx) => tx.read(_slot));

    if (raw == null || raw == _cleared) return null;

    if (raw is! String) {
      throw const FormatException('Invalid journal record.');
    }

    final record = businessObject(jsonDecode(raw));
    final payload = record['payload'];
    final hash = record['hash'];

    if (payload is! String ||
        hash is! String ||
        await store.sha256(payload) != hash) {
      throw const FormatException('Journal integrity failure.');
    }

    final envelope = businessObject(jsonDecode(payload));
    final original = businessObject(envelope['original']);

    if (envelope.length != 2 ||
        !_acceptsOperation(envelope['operation']) ||
        original['expectedCafeId'] != workspace.cafeId ||
        original['expectedMembershipGeneration'] !=
            workspace.membershipGeneration) {
      throw const FormatException('Journal scope mismatch.');
    }

    return (hash: hash, envelope: envelope);
  }

  Future<void> clearResolved(String hash) async {
    if (!workspace.isActive || !workspace.isOwner) {
      throw const BusinessInsightsFailure('session');
    }
    await store.engine.transaction((tx) async {
      final raw = await tx.read(_slot);

      if (raw == null || raw == _cleared) return;

      final record = businessObject(jsonDecode(raw as String));

      if (record['hash'] == hash) {
        await tx.put(_slot, _cleared);
      }
    });
  }
}

/// Read-only monthly analytics service.
/// Sales mutations use the separate receipt coordinator.
class BusinessInsightsService {
  final WorkspaceSession workspace;
  final WorkspaceSession? Function() currentWorkspace;
  final BusinessInsightsTransport transport;
  final _photoCache = <(String, int), (DateTime, Future<Uint8List?>)>{};
  Future<void> _photoReadTail = Future.value();
  int? _photoAuthority;

  BusinessInsightsService({
    required this.workspace,
    required this.currentWorkspace,
    required this.transport,
  });

  void requireCurrent() {
    if (!workspace.isActive || !identical(workspace, currentWorkspace())) {
      throw const BusinessInsightsFailure('session');
    }
  }

  Future<Uint8List?> readMenuPhoto(String menuId, int version) async {
    requireCurrent();
    final revision = workspace.authorityRevision;
    if (_photoAuthority != revision) {
      _photoCache.clear();
      _photoAuthority = revision;
    }
    void check() {
      requireCurrent();
      if (workspace.authorityRevision != revision) {
        throw const BusinessInsightsFailure('session');
      }
    }

    final key = (menuId, version);
    final cached = _photoCache[key];
    final now = DateTime.now();
    if (cached != null && now.isBefore(cached.$1)) {
      final photo = await cached.$2;
      check();
      return photo;
    }
    Future<Uint8List?> fetch() async {
      check();
      final reply = await transport.post('/workspace-menu/photo-read', {
        'expectedCafeId': workspace.cafeId,
        'expectedMembershipGeneration': workspace.membershipGeneration,
        'menuId': menuId,
        'photoVersion': version,
      }, requireEpisode: check);
      check();
      final jpeg = reply['jpeg'];
      if (reply['cafeId'] != workspace.cafeId ||
          reply['menuId'] != menuId ||
          reply['photoVersion'] != version ||
          !reply.containsKey('jpeg')) {
        throw const FormatException('Invalid Menu photo response.');
      }
      if (jpeg == null) return null;
      if (jpeg is! String || jpeg.length > 43692) {
        throw const FormatException('Invalid Menu photo.');
      }
      final bytes = base64Decode(jpeg);
      if (bytes.isEmpty ||
          bytes.length > ProfilePhotoProcessor.maxMenuPhotoBytes) {
        throw const FormatException('Invalid Menu photo size.');
      }
      return bytes;
    }

    // Leave the other per-user Worker slot available for interactive actions.
    final request = _photoReadTail.then((_) => fetch());
    _photoReadTail = request.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    _photoCache.remove(key);
    if (_photoCache.length >= 40) _photoCache.remove(_photoCache.keys.first);
    _photoCache[key] = (now.add(const Duration(minutes: 2)), request);
    try {
      return await request;
    } catch (_) {
      if (identical(_photoCache[key]?.$2, request)) _photoCache.remove(key);
      rethrow;
    }
  }

  Future<List<BusinessJson>> Function(String, {String? importId})
  _datasetSectionReader(String start, String end, void Function() check) {
    String? snapshot;
    var requests = 0;
    return (String section, {String? importId}) async {
      final rows = <BusinessJson>[];
      final ids = <String>{};
      final cursors = <String>{};
      BusinessJson? cursor;
      do {
        check();
        if (++requests > 500) throw const FormatException('export-size');
        final response = await transport.post('/dataset-export/read', {
          ...workspace.mutationData,
          'section': section,
          'start': start,
          'end': end,
          'snapshot': ?snapshot,
          'importId': ?importId,
          'cursor': ?cursor,
        }, requireEpisode: check);
        check();
        final token = response['snapshot'];
        final page = response['rows'];
        if (response['cafeId'] != workspace.cafeId ||
            response['section'] != section ||
            response['start'] != start ||
            response['end'] != end ||
            token is! String ||
            (snapshot != null && snapshot != token) ||
            page is! List ||
            page.length > 12) {
          throw const FormatException('export-integrity');
        }
        snapshot = token;
        for (final raw in page) {
          final row = businessObject(raw);
          final id = row['id'];
          if (id is! String || id.isEmpty || !ids.add(id)) {
            throw const FormatException('export-integrity');
          }
          rows.add(row);
        }
        final next = response['nextCursor'];
        cursor = next == null ? null : businessObject(next);
        if (cursor != null &&
            (page.isEmpty ||
                (section != 'imports' && page.length != 12) ||
                !cursors.add(jsonEncode(cursor)))) {
          throw const FormatException('export-integrity');
        }
        if (const {'ingredients', 'menus', 'sales'}.contains(section) &&
            rows.length > 500) {
          throw const FormatException('export-size');
        }
      } while (cursor != null);
      return rows;
    };
  }

  Future<Map<String, List<BusinessJson>>> readDatasetExport({
    required String start,
    required String end,
  }) async {
    final revision = workspace.authorityRevision;
    void check() {
      requireCurrent();
      if (!workspace.isOwner || workspace.authorityRevision != revision) {
        throw const BusinessInsightsFailure('permission-denied');
      }
    }

    final read = _datasetSectionReader(start, end, check);
    final ingredients = await read('ingredients');
    final menus = await read('menus');
    final sales = await read('sales');
    final bindings = <(String, Object?), BusinessJson>{};
    for (final row in await read('bindings')) {
      final key = (row['kind'] as String, row['createdId']);
      if (bindings.containsKey(key)) {
        throw const FormatException('export-integrity');
      }
      bindings[key] = row;
    }
    final missing = bindings.entries
        .where((entry) => entry.value['original'] == null)
        .map((entry) => entry.key)
        .toSet();
    final originals = <(String, Object?), Map<String, Object?>>{};
    final ambiguous = <(String, Object?)>{};
    if (missing.isNotEmpty) {
      for (final dataset in await read('imports')) {
        for (final receipt in await read(
          'receipts',
          importId: dataset['id'] as String,
        )) {
          final key = (receipt['kind'] as String, receipt['createdId']);
          if (!missing.contains(key)) continue;
          final original = businessObject(receipt['original']);
          if (originals.containsKey(key) &&
              jsonEncode(originals[key]) != jsonEncode(original)) {
            ambiguous.add(key);
          }
          originals[key] = original;
        }
      }
    }
    BusinessJson identity(String kind, Object? id) {
      final key = (kind, id);
      final binding = bindings[key];
      final original =
          binding?['original'] ??
          (ambiguous.contains(key) ? null : originals[key]);
      return {
        'source namespace': binding?['namespace'],
        'external id': binding?['externalId'],
        'source fingerprint': binding?['fingerprint'],
        'original values': original == null ? null : jsonEncode(original),
        'direct import': binding != null && original == null
            ? 'reporting-only'
            : 'verify existing',
      };
    }

    final items = {for (final row in ingredients) row['id']};
    final menuIds = {for (final row in menus) row['id']};
    final links = <BusinessJson>[];
    for (final menu in menus) {
      final seen = <Object?>{};
      for (final raw in menu['links'] as List) {
        final link = businessObject(raw);
        if (!items.contains(link['itemId']) || !seen.add(link['itemId'])) {
          throw const FormatException('export-integrity');
        }
        links.add({
          'menu canonical id': menu['id'],
          'ingredient canonical id': link['itemId'],
          'quantity per serving': link['quantity'],
          'unit': link['unit'],
        });
      }
    }
    final ledger = <Object?, BusinessJson>{};
    final inRange = {for (final sale in sales) sale['id']};
    for (final sale in sales) {
      ledger[sale['id']] = {...sale}..remove('linked');
      final linked = sale['linked'];
      if (linked != null) {
        final event = businessObject(linked);
        ledger.putIfAbsent(event['id'], () => event);
      }
    }
    if (ledger.length > 500 || links.length > 500) {
      throw const FormatException('export-size');
    }
    check();
    return {
      'Ingredients': [
        for (final row in ingredients)
          {
            'canonical id': row['id'],
            'ingredient': row['name'],
            'ingredient category': row['category'],
            'quantity': row['quantity'],
            'unit': row['unit'],
            'expiry date': row['expiryDate'],
            'lifecycle': row['status'],
            'photo': row['photo'],
            if (row['cost'] case final Map cost) ...{
              'purchase cost sen': cost['amountSen'],
              'purchase quantity': cost['quantity'],
              'purchase unit': cost['unit'],
            },
            ...identity('ingredient', row['id']),
          },
      ],
      'Menus': [
        for (final row in menus)
          {
            'canonical id': row['id'],
            'menu name': row['name'],
            'menu category': row['category'],
            'serving yield': row['yield'],
            'selling price sen': row['price'],
            'price basis': row['basis'],
            'lifecycle': row['status'],
            'photo': row['photo'],
            'recipe': row['recipe'],
            ...identity('menu', row['id']),
            if (row['status'] == 'legacy') 'direct import': 'reporting-only',
          },
      ],
      'Menu Ingredients': links,
      'Sales History': [
        for (final row in ledger.values)
          {
            'event id': row['id'],
            'event type': row['type'],
            'business date': row['businessDate'],
            'menu canonical id': row['menuId'],
            'menu name': row['menuName'],
            'quantity': row['quantity'],
            'unit price sen': row['unitPriceSen'],
            'revenue sen': row['revenueSen'],
            'source namespace': row['source'],
            'external id': row['sourceId'],
            'original event id': row['originalId'],
            'correction reason': row['reason'],
            'range inclusion': inRange.contains(row['id'])
                ? 'selected range'
                : 'linked event only',
            'direct import':
                menuIds.contains(row['menuId']) &&
                    (row['type'] == 'sale'
                        ? row['sourceId'] != null
                        : row['reason'] != null &&
                              ledger[row['originalId']]?['sourceId'] != null)
                ? 'verify existing'
                : 'reporting-only',
          },
      ],
    };
  }

  Future<BusinessJson> readWorkspaceMenus({
    BusinessJson? cursor,
    bool inactive = false,
  }) async {
    requireCurrent();
    final revision = workspace.authorityRevision;

    void checkEpisode() {
      requireCurrent();
      if (inactive && !workspace.isOwner) {
        throw const BusinessInsightsFailure('permission-denied');
      }
      if (revision != workspace.authorityRevision) {
        throw const BusinessInsightsFailure('stale-session');
      }
    }

    checkEpisode();
    try {
      final result = await _readWorkspaceMenusOnce(
        cursor: cursor,
        inactive: inactive,
      );
      checkEpisode();
      return result;
    } on BusinessInsightsFailure catch (failure) {
      const retryable = {
        'temporary-read-failure',
        'request-timeout',
        'network-failure',
      };

      if (!retryable.contains(failure.code) || failure.outcomeUnknown) {
        rethrow;
      }

      checkEpisode();
      await Future<void>.delayed(const Duration(milliseconds: 400));
      checkEpisode();

      final result = await _readWorkspaceMenusOnce(
        cursor: cursor,
        inactive: inactive,
      );
      checkEpisode();
      return result;
    }
  }

  Future<BusinessJson> _readWorkspaceMenusOnce({
    BusinessJson? cursor,
    bool inactive = false,
  }) async {
    final mode = inactive ? 'archived' : 'active';

    if (inactive && !workspace.isOwner) {
      throw const BusinessInsightsFailure('permission-denied');
    }
    requireCurrent();
    final revision = workspace.authorityRevision;

    void check() {
      requireCurrent();

      if (inactive && !workspace.isOwner) {
        throw const BusinessInsightsFailure('permission-denied');
      }
      if (workspace.authorityRevision != revision) {
        throw const FormatException('Workspace changed.');
      }
    }

    if (cursor != null &&
        (cursor['cafeId'] != workspace.cafeId ||
            cursor['mode'] != mode ||
            cursor['menuId'] is! String)) {
      throw const FormatException('Invalid Menu cursor.');
    }

    final result = await transport.post('/workspace-menu/list', {
      'expectedCafeId': workspace.cafeId,
      'expectedMembershipGeneration': workspace.membershipGeneration,
      'mode': mode,
      'limit': 10,
      'cursor': ?cursor,
    }, requireEpisode: check);

    check();

    final rows = result['menus'];

    if (result['cafeId'] != workspace.cafeId ||
        rows is! List ||
        rows.length > 10) {
      throw const FormatException('Invalid Menu response.');
    }

    final seen = <String>{};

    for (final raw in rows) {
      final menu = businessObject(raw);
      final id = menu['menuId'];
      final name = menu['menuName'];
      final price = menu['sellingPriceSen'];
      final servings = menu['servingYield'];
      final ingredients = menu['ingredientRequirements'];
      final version = menu['version'];
      final photoVersion = menu['photoVersion'];

      if (menu['cafeId'] != workspace.cafeId ||
          menu['configuration'] != 'registered' ||
          !const [null, 'food', 'beverage'].contains(menu['categoryId']) ||
          !_validMenuClassification(
            menu['classificationId'],
            menu['categoryId'],
          ) ||
          !const [null, 'per_serving'].contains(menu['sellingPriceBasis']) ||
          menu['state'] != mode ||
          (photoVersion == null
              ? menu.containsKey('hasCustomPhoto')
              : photoVersion is! int ||
                    photoVersion < 1 ||
                    photoVersion > 9007199254740991 ||
                    menu['hasCustomPhoto'] is! bool) ||
          id is! String ||
          id.isEmpty ||
          id.length > 123 ||
          !seen.add(id) ||
          name is! String ||
          name.trim().isEmpty ||
          name.length > 120 ||
          price is! int ||
          price < 0 ||
          price > 100000000 ||
          servings is! int ||
          servings < 1 ||
          servings > 20 ||
          ingredients is! List ||
          ingredients.isEmpty ||
          ingredients.length > 10 ||
          version is! int ||
          version < 1 ||
          version > 9007199254740991) {
        throw const FormatException('Invalid Menu configuration.');
      }

      final itemIds = <String>{};

      for (final rawItem in ingredients) {
        final item = businessObject(rawItem);
        final itemId = item['itemId'];
        final quantity = item['quantity'];
        final unit = item['unit'];

        if (itemId is! String ||
            itemId.isEmpty ||
            itemId.contains('/') ||
            !itemIds.add(itemId) ||
            !const {'g', 'kg', 'ml', 'L', 'pcs'}.contains(unit) ||
            quantity is! String ||
            quantity.length > 32 ||
            !RegExp(r'^\d+(?:\.\d+)?$').hasMatch(quantity)) {
          throw const FormatException('Invalid Menu ingredient.');
        }

        final parts = quantity.split('.');
        final fraction = parts.length == 2
            ? parts.last.replaceFirst(RegExp(r'0+$'), '')
            : '';

        final precision = unit == 'kg' || unit == 'L' ? 3 : 0;

        if (fraction.length > precision) {
          throw const FormatException('Invalid Menu precision.');
        }

        final whole = BigInt.parse(parts.first);
        final factor = BigInt.from(precision == 3 ? 1000 : 1);
        final fractional = fraction.isEmpty
            ? BigInt.zero
            : BigInt.parse(fraction.padRight(precision, '0'));

        final base = whole * factor + fractional;

        if (base <= BigInt.zero || base > BigInt.from(9007199254740991)) {
          throw const FormatException('Invalid Menu quantity.');
        }
      }
    }

    final next = result['nextCursor'];

    if (next != null) {
      final value = businessObject(next);

      if (value['cafeId'] != workspace.cafeId ||
          value['mode'] != mode ||
          value['menuId'] is! String ||
          !seen.contains(value['menuId']) ||
          value['menuId'] == cursor?['menuId']) {
        throw const FormatException('Invalid Menu cursor.');
      }
    }

    return result;
  }

  final _initialMonthReads = <(String, int), Future<BusinessJson>>{};

  Future<BusinessJson> readMonth(
    String month, {
    bool shareInitial = false,
  }) async {
    requireCurrent();
    final revision = workspace.authorityRevision;
    final key = (month, revision);
    if (!shareInitial) {
      // A refresh must not let a later initial consumer join an older read.
      _initialMonthReads.remove(key);
      return _readMonthWithRetry(month);
    }
    final pending = _initialMonthReads.putIfAbsent(
      key,
      () => _readMonthWithRetry(month),
    );
    try {
      final result = await pending;
      requireCurrent();
      if (workspace.authorityRevision != revision) {
        throw const BusinessInsightsFailure('stale-session');
      }
      return result;
    } finally {
      if (identical(_initialMonthReads[key], pending)) {
        _initialMonthReads.remove(key);
      }
    }
  }

  Future<BusinessJson> _readMonthWithRetry(String month) async {
    requireCurrent();
    final revision = workspace.authorityRevision;

    void checkEpisode() {
      requireCurrent();
      if (revision != workspace.authorityRevision) {
        throw const BusinessInsightsFailure('stale-session');
      }
    }

    try {
      final result = await _readMonthOnce(month);
      checkEpisode();
      return result;
    } on BusinessInsightsFailure catch (failure) {
      const retryable = {
        'temporary-read-failure',
        'request-timeout',
        'network-failure',
      };

      if (!retryable.contains(failure.code) || failure.outcomeUnknown) {
        rethrow;
      }

      checkEpisode();
      await Future<void>.delayed(const Duration(milliseconds: 400));
      checkEpisode();

      final result = await _readMonthOnce(month);
      checkEpisode();
      return result;
    }
  }

  Future<BusinessJson> _readMonthOnce(String month) async {
    requireCurrent();

    if (!RegExp(r'^[2-9]\d{3}-(0[1-9]|1[0-2])$').hasMatch(month) ||
        month == '9999-12') {
      throw const FormatException('Invalid business month.');
    }

    final revision = workspace.authorityRevision;

    final result = await transport.post(
      '/business-insights/read',
      {...workspace.mutationData, 'month': month},
      requireEpisode: () {
        requireCurrent();
        if (revision != workspace.authorityRevision) {
          throw const BusinessInsightsFailure('stale-session');
        }
      },
    );

    requireCurrent();

    if (revision != workspace.authorityRevision ||
        result['cafeId'] != workspace.cafeId ||
        result['month'] != month) {
      throw const BusinessInsightsFailure('stale-session');
    }

    final coverage = businessObject(result['coverage']);

    for (final field in [
      'salesComplete',
      'movementsComplete',
      'receiptsComplete',
    ]) {
      if (coverage[field] is! bool) {
        throw const FormatException('Invalid coverage.');
      }
    }

    final unmatched = coverage['unmatchedRecipeMovements'];

    if (unmatched is! int || unmatched < 0) {
      throw const FormatException('Invalid receipt coverage.');
    }

    if (coverage['salesComplete'] == false &&
        (result['sales'] != null || result['salesHistory'] != null)) {
      throw const FormatException('Incomplete sales exposure.');
    }

    if (coverage['salesComplete'] == true) {
      final sales = businessObject(result['sales']);
      businessObject(sales['totals']);
      for (final field in ['daily', 'bestSelling', 'slowMoving']) {
        _analyticsRows(sales[field]);
      }
      _analyticsRows(result['salesHistory']);
    }

    final inventory = businessObject(result['inventory']);
    for (final item in _analyticsRows(inventory['items'])) {
      businessObject(item['totals']);
      _analyticsRows(item['daily']);
    }

    return result;
  }

  List<BusinessJson> _analyticsRows(Object? value) {
    if (value is! List) {
      throw const FormatException('Invalid analytics rows.');
    }
    return value.map(businessObject).toList(growable: false);
  }
}

/// Validates the public event returned by the canonical Sales API.
BusinessJson validateBusinessSaleReceipt(
  Object? value,
  String operation,
  BusinessJson original, {
  bool includeFinancials = true,
}) {
  final event = businessObject(value);

  void invalid() {
    throw const FormatException('Invalid Sales receipt.');
  }

  bool validId(Object? value) =>
      value is String && value.isNotEmpty && value.length <= 128;

  bool validEventId(Object? value) =>
      value is String && RegExp(r'^[a-f0-9]{64}$').hasMatch(value);

  if (event['schemaVersion'] != 1 ||
      !validEventId(event['eventId']) ||
      !validId(event['menuId']) ||
      event['menuName'] is! String ||
      (event['menuName'] as String).trim().isEmpty ||
      (event['menuName'] as String).length > 120 ||
      event['replayed'] is! bool) {
    invalid();
  }

  for (final field in ['savedRecipeId', 'photoId']) {
    if (!event.containsKey(field) ||
        (event[field] != null && !validId(event[field]))) {
      invalid();
    }
  }

  final quantity = event['quantity'];
  final price = event['unitPriceSen'];
  final cost = event['unitCostSen'];

  if (quantity is! int ||
      quantity == 0 ||
      quantity.abs() > 100000 ||
      price is! int ||
      price < 0 ||
      price > 100000000 ||
      !event.containsKey('unitCostSen') ||
      (!includeFinancials && cost != null) ||
      (cost != null && (cost is! int || cost < 0 || cost > 100000000))) {
    throw const FormatException('Invalid receipt amounts.');
  }

  if (event['revenueSen'] is! int ||
      event['revenueSen'] != quantity * price ||
      !event.containsKey('grossProfitSen')) {
    invalid();
  }

  final expectedProfit = cost == null
      ? null
      : quantity * (price - (cost as int));

  if (event['grossProfitSen'] != expectedProfit ||
      (expectedProfit != null && event['grossProfitSen'] is! int)) {
    invalid();
  }

  final date = event['businessDate'];

  if (date is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date)) {
    throw const FormatException('Invalid receipt date.');
  }

  final parsed = DateTime.tryParse('${date}T00:00:00Z');

  if (parsed == null || parsed.toIso8601String().substring(0, 10) != date) {
    invalid();
  }

  if (operation == 'record') {
    if (event['type'] != 'sale' ||
        quantity <= 0 ||
        !event.containsKey('originalEventId') ||
        event['originalEventId'] != null) {
      invalid();
    }

    for (final field in [
      'menuName',
      'quantity',
      'unitPriceSen',
      if (includeFinancials && original['registeredSale'] == null)
        'unitCostSen',
      'businessDate',
    ]) {
      if (event[field] != original[field]) invalid();
    }

    if (original['menuId'] != null && event['menuId'] != original['menuId']) {
      invalid();
    }

    for (final field in ['savedRecipeId', 'photoId']) {
      if (original[field] != null && event[field] != original[field]) {
        invalid();
      }
    }
  } else if (operation == 'correct') {
    if (event['type'] != 'reversal' ||
        quantity >= 0 ||
        !validEventId(event['originalEventId']) ||
        event['originalEventId'] != original['originalEventId'] ||
        event['eventId'] == event['originalEventId']) {
      invalid();
    }
  } else {
    invalid();
  }

  return event;
}

/// Builds a validated flat record request using the captured workspace.
BusinessJson buildBusinessSaleRequest({
  required WorkspaceSession workspace,
  required String menuName,
  required int quantity,
  required String unitPrice,
  required String businessDate,
  String? unitCost,
  String? menuId,
  String? savedRecipeId,
  String? photoId,
  DateTime? now,
}) {
  if (!workspace.isActive) {
    throw const BusinessInsightsFailure('session');
  }

  final name = menuName.trim();

  if (name.isEmpty || name.length > 120 || quantity < 1 || quantity > 100000) {
    throw const FormatException('Invalid sale input.');
  }

  final parsed = DateTime.tryParse('${businessDate}T00:00:00Z');

  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(businessDate) ||
      parsed == null ||
      parsed.toIso8601String().substring(0, 10) != businessDate ||
      businessDate.compareTo(malaysiaBusinessDate(now ?? DateTime.now())) > 0) {
    throw const FormatException('Invalid business date.');
  }

  for (final id in [menuId, savedRecipeId, photoId]) {
    if (id != null && (id.isEmpty || id.length > 128 || id.trim() != id)) {
      throw const FormatException('Invalid menu association.');
    }
  }

  return Map<String, Object?>.unmodifiable({
    ...workspace.mutationData,
    'idempotencyKey': newBusinessOperationKey(),
    'menuName': name,
    'quantity': quantity,
    'unitPriceSen': businessMoneySen(unitPrice),
    'businessDate': businessDate,
    if (unitCost != null && unitCost.trim().isNotEmpty)
      'unitCostSen': businessMoneySen(unitCost),
    'menuId': ?menuId,
    'savedRecipeId': ?savedRecipeId,
    'photoId': ?photoId,
  });
}

/// Builds a full reversal request. Replacement is a separate sale.
BusinessJson buildBusinessCorrectionRequest({
  required WorkspaceSession workspace,
  required String originalEventId,
  required String reason,
}) {
  if (!workspace.isActive || !workspace.isOwner) {
    throw const BusinessInsightsFailure('permission-denied');
  }

  final explanation = reason.trim();

  if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(originalEventId) ||
      explanation.isEmpty ||
      explanation.length > 240) {
    throw const FormatException('Invalid reversal input.');
  }

  return Map<String, Object?>.unmodifiable({
    ...workspace.mutationData,
    'idempotencyKey': newBusinessOperationKey(),
    'originalEventId': originalEventId,
    'reason': explanation,
  });
}

/// A claimed operation is dispatched at most once by this coordinator.
/// Every recovery attempt observes the original receipt only.
class BusinessSalesCoordinator {
  final BusinessInsightsService service;
  final BusinessSalesJournal journal;

  bool _busy = false;

  BusinessSalesCoordinator({required this.service, required this.journal}) {
    if (!identical(service.workspace, journal.workspace)) {
      throw const BusinessInsightsFailure('session');
    }
  }

  // Keep the original ticket identity separate from the locale-scoped cache.
  String get _promotionSlot => '${journal._slot}/promotion';
  static final _promotionTicket = RegExp(r'^[a-f0-9]{64}$');
  static final _promotionMonth = RegExp(r'^\d{4}-(0[1-9]|1[0-2])$');

  Future<BusinessJson> businessRecommendation({
    required bool recover,
    bool entryOnly = false,
    String? locale,
    String? period,
    required void Function() requirePage,
  }) => _exclusive(() async {
    final workspace = service.workspace;
    final revision = workspace.authorityRevision;
    void check() {
      requirePage();
      service.requireCurrent();
      if (!workspace.isActive || workspace.authorityRevision != revision) {
        throw const BusinessInsightsFailure('session');
      }
    }

    check();
    final engine = journal.store.engine;
    final saved = await engine.transaction((tx) => tx.read(_promotionSlot));
    check();
    String month = malaysiaBusinessDate(DateTime.now()).substring(0, 7);
    final currentMonth = month;
    String? ticket;
    String? ticketLocale = locale;
    String? ticketPeriod = period;
    if (period != null &&
        (locale == null || !['weekly', 'monthly'].contains(period))) {
      throw const BusinessInsightsFailure('invalid-response');
    }
    String cacheKey(String? language, String? horizon) => horizon == null
        ? '$_promotionSlot/cache/$language'
        : '$_promotionSlot/cache/$language/$horizon';
    var continuation = locale != null;
    String getRecord() => jsonEncode({
      'month': month,
      'ticketId': ticket,
      'locale': ?ticketLocale,
      'period': ?ticketPeriod,
      if (continuation) 'continuation': true,
    });
    final cacheSlot = cacheKey(locale, period);
    BusinessJson? cached;

    Future<BusinessJson> request(String action) async {
      check();
      final response = await service.transport.post('/ai/promotion', {
        ...workspace.mutationData,
        'action': action,
        'month': month,
        'resultVersion': 2,
        'adviceLocale': ?ticketLocale,
        'period': ?ticketPeriod,
        if (continuation) 'continuation': true,
        if (action == 'issue' && cached != null)
          'cachedContext': cached['contextDigest'],
        if (action != 'issue') 'ticketId': ticket,
      }, requireEpisode: check);
      check();
      if (response['cafeId'] != workspace.cafeId ||
          response['month'] != month) {
        throw const BusinessInsightsFailure('session');
      }
      return response;
    }

    if (saved != null && saved != BusinessSalesJournal._cleared) {
      final record = businessObject(jsonDecode(saved as String));
      final id = record['ticketId'];
      final storedMonth = record['month'];
      if (id is! String ||
          !_promotionTicket.hasMatch(id) ||
          storedMonth is! String ||
          !_promotionMonth.hasMatch(storedMonth)) {
        throw const BusinessInsightsFailure('pending-operation');
      }
      ticket = id;
      month = storedMonth;
      final storedLocale = record['locale'];
      if (storedLocale != null &&
          storedLocale != 'en' &&
          storedLocale != 'ms') {
        throw const BusinessInsightsFailure('pending-operation');
      }
      ticketLocale = storedLocale as String?;
      final storedPeriod = record['period'];
      if (storedPeriod != null &&
          (ticketLocale == null ||
              record['continuation'] != true ||
              !['weekly', 'monthly'].contains(storedPeriod))) {
        throw const BusinessInsightsFailure('pending-operation');
      }
      ticketPeriod = storedPeriod as String?;
      continuation = record['continuation'] == true && ticketLocale != null;
      // Resume from the original ticket without requesting provider dispatch.
      recover = true;
    } else if (recover) {
      return {'status': entryOnly ? 'ready' : 'unavailable'};
    }

    if (!recover) {
      if (locale != null) {
        final value = await engine.transaction((tx) => tx.read(cacheSlot));
        check();
        if (value is String) {
          try {
            cached = _validateBusinessRecommendation(
              jsonDecode(value),
              month,
              locale,
              period,
            );
          } on FormatException {
            cached = null;
          } on BusinessInsightsFailure {
            cached = null;
          }
        }
      }
      if (entryOnly) {
        // With a digest, issue checks the cache without admitting a ticket.
        // A miss must never fall through to the manual admission path.
        if (cached != null &&
            (await request('issue'))['status'] == 'cache-match') {
          return {'status': 'completed', 'result': cached};
        }
        return const {'status': 'ready'};
      }
      var issued = await request('issue');
      if (continuation && cached != null && issued['status'] == 'cache-miss') {
        cached = null;
        issued = await request('issue');
      }
      if (issued['status'] == 'insufficient-data') return issued;
      if (issued['status'] == 'cache-match' && cached != null) {
        return {'status': 'completed', 'result': cached};
      }
      final id = issued['ticketId'];
      if (issued['status'] != 'issued' ||
          id is! String ||
          !_promotionTicket.hasMatch(id)) {
        throw const BusinessInsightsFailure('invalid-response');
      }
      ticket = id;
      final claimed = await engine.transaction((tx) async {
        final current = await tx.read(_promotionSlot);
        check();
        if (current != null && current != BusinessSalesJournal._cleared) {
          return false;
        }
        await tx.put(_promotionSlot, getRecord());
        return true;
      });
      check();
      if (!claimed) throw const BusinessInsightsFailure('pending-operation');
    }

    String status;
    BusinessJson? result;
    try {
      var response = await request(recover ? 'status' : 'generate');
      if (continuation && response['status'] == 'pending') {
        response = await request('settle');
      }
      final state = response['status'];
      if (state == 'completed') {
        result = _validateBusinessRecommendation(
          response['result'],
          month,
          ticketLocale,
          ticketPeriod,
        );
      } else if (state != 'pending' &&
          !(state == 'unavailable' && (recover || continuation) ||
              !recover && state == 'insufficient-data')) {
        throw const BusinessInsightsFailure('invalid-response');
      }
      status = state as String;
    } on BusinessInsightsFailure {
      check();
      // Recovery starts with status on the persisted ticket, even after a
      // malformed response or a rejection after the issue step.
      throw const BusinessInsightsFailure('pending-operation');
    }
    if (status != 'pending') {
      await engine.transaction((tx) async {
        final current = await tx.read(_promotionSlot);
        check();
        if (current == getRecord()) {
          if (result != null && ticketLocale != null) {
            await tx.put(
              cacheKey(ticketLocale, ticketPeriod),
              jsonEncode(result),
            );
          }
          await tx.put(_promotionSlot, BusinessSalesJournal._cleared);
        }
      });
      check();
    }
    if (result != null &&
        (month != currentMonth ||
            (ticketLocale != null && ticketLocale != locale) ||
            (ticketPeriod != null && ticketPeriod != period))) {
      return const {'status': 'unavailable'};
    }
    return {
      'status': status,
      'result': ?result,
      if (recover) 'recovered': true,
    };
  });

  BusinessJson _validateBusinessRecommendation(
    Object? raw,
    String month,
    String? locale,
    String? period,
  ) {
    final result = businessObject(raw);
    final days = result['recordedDays'];
    final rows = result['recommendations'];
    if (result['schemaVersion'] != 2 ||
        result['provider'] != 'groq' ||
        result['cafeId'] != service.workspace.cafeId ||
        result['month'] != month ||
        days is! int ||
        days < 0 ||
        days > 31 ||
        rows is! List ||
        (rows.isEmpty && locale == null) ||
        rows.length > 3) {
      throw const BusinessInsightsFailure('invalid-response');
    }
    if (locale != null) {
      final advice = businessObject(result['advice']);
      final digest = result['contextDigest'];
      final day = result['businessDay'];
      final parsedDay = day is String ? DateTime.tryParse(day) : null;
      final evidenceMonth = result['evidenceMonth'];
      final validPeriod = period == null
          ? result['period'] == null &&
                result['targetStart'] == null &&
                result['targetEnd'] == null
          : parsedDay != null &&
                result['period'] == period &&
                result['targetStart'] ==
                    DateTime.utc(
                      parsedDay.year,
                      parsedDay.month,
                      parsedDay.day + 1,
                    ).toIso8601String().substring(0, 10) &&
                result['targetEnd'] ==
                    DateTime.utc(
                      parsedDay.year,
                      parsedDay.month,
                      parsedDay.day + (period == 'weekly' ? 7 : 30),
                    ).toIso8601String().substring(0, 10);
      final evidenceThrough = result['evidenceThrough'];
      final monthStart = DateTime.tryParse('$month-01');
      final previousEnd = monthStart == null
          ? null
          : DateTime.utc(
              monthStart.year,
              monthStart.month,
              0,
            ).toIso8601String().substring(0, 10);
      final validEvidence =
          evidenceMonth == null && evidenceThrough == null ||
          previousEnd != null &&
              evidenceMonth == previousEnd.substring(0, 7) &&
              evidenceThrough == previousEnd;
      bool text(Object? value, [int? max]) =>
          value is String &&
          value.trim().isNotEmpty &&
          (max == null || value.length <= max);
      final actions = advice['actions'];
      final prose = [
        advice['situation'],
        advice['outlook'],
        advice['strategy'],
        advice['reason'],
      ];
      final identities = <String>{};
      if (result['locale'] != locale ||
          digest is! String ||
          !_promotionTicket.hasMatch(digest) ||
          day is! String ||
          day.length != 10 ||
          !day.startsWith('$month-') ||
          !validEvidence ||
          !validPeriod ||
          parsedDay == null ||
          parsedDay.toIso8601String().substring(0, 10) != day ||
          days == 0 ||
          !prose.every((value) => value == null || value is String) ||
          actions is! List ||
          actions.length > 3 ||
          !actions.every(text) ||
          (actions.isEmpty && !prose.any(text))) {
        throw const BusinessInsightsFailure('invalid-response');
      }
      for (final value in rows) {
        final row = businessObject(value);
        final id = row['menuId'];
        final quantity = row['recordedQuantity'];
        if (row.length != 4 ||
            id is! String ||
            !text(id, 123) ||
            !identities.add(id) ||
            !text(row['menuName'], 120) ||
            quantity is! int ||
            quantity < 0 ||
            row['ready'] is! bool) {
          throw const BusinessInsightsFailure('invalid-response');
        }
      }
      return result;
    }
    final categories = <Object?>{};
    final menus = <Object?>{};
    final validated = <BusinessJson>[];
    for (final value in rows) {
      final row = businessObject(value);
      final name = row['menuName'];
      final id = row['menuId'];
      final category = row['category'];
      final servings = row['servings'];
      final quantity = row['recordedQuantity'];
      final shortages = row['shortages'];
      if (row.length != 8 ||
          !const {'prepare', 'promote', 'restock'}.contains(category) ||
          !categories.add(category) ||
          id is! String ||
          id.isEmpty ||
          id.length > 123 ||
          !menus.add(id) ||
          name is! String ||
          name.trim().isEmpty ||
          name.length > 120 ||
          RegExp(r'[\x00-\x1f\x7f-\x9f]').hasMatch(name) ||
          servings is! int ||
          servings < 1 ||
          servings > 20 ||
          quantity is! int ||
          quantity < 0 ||
          row['menuVersion'] is! int ||
          (row['menuVersion'] as int) < 1 ||
          row['recordedRevenueSen'] is! int ||
          (row['recordedRevenueSen'] as int) < 0 ||
          shortages is! List ||
          shortages.length > 10 ||
          (category == 'restock' ? shortages.isEmpty : shortages.isNotEmpty)) {
        throw const BusinessInsightsFailure('invalid-response');
      }
      final items = <String>{};
      for (final rawShortage in shortages) {
        final shortage = businessObject(rawShortage);
        final item = shortage['itemId'];
        final required = shortage['requiredBase'];
        final available = shortage['availableBase'];
        final missing = shortage['missingBase'];
        if (shortage.length != 5 ||
            item is! String ||
            item.isEmpty ||
            item.length > 128 ||
            !items.add(item) ||
            !const {'g', 'ml', 'pcs'}.contains(shortage['unit']) ||
            required is! int ||
            available is! int ||
            available < 0 ||
            missing is! int ||
            missing <= 0 ||
            required - available != missing) {
          throw const BusinessInsightsFailure('invalid-response');
        }
      }
      validated.add(row);
    }
    return {...result, 'recommendations': List.unmodifiable(validated)};
  }

  Future<T> _exclusive<T>(Future<T> Function() action) async {
    if (_busy) {
      throw const BusinessInsightsFailure('operation-in-progress');
    }

    _busy = true;

    try {
      return await action();
    } finally {
      _busy = false;
    }
  }

  void _check(int revision) {
    service.requireCurrent();

    if (service.workspace.authorityRevision != revision) {
      throw const BusinessInsightsFailure('stale-session');
    }
  }

  Future<BusinessJson> record({
    required String menuName,
    required int quantity,
    required String unitPrice,
    required String businessDate,
    String? unitCost,
    String? menuId,
    String? savedRecipeId,
    String? photoId,
  }) => _exclusive(() async {
    service.requireCurrent();

    final original = buildBusinessSaleRequest(
      workspace: service.workspace,
      menuName: menuName,
      quantity: quantity,
      unitPrice: unitPrice,
      businessDate: businessDate,
      unitCost: unitCost,
      menuId: menuId,
      savedRecipeId: savedRecipeId,
      photoId: photoId,
    );

    return _dispatch('record', original);
  });

  Future<BusinessJson> recordRegistered({
    required BusinessJson menu,
    required int quantity,
    List<Map<String, Object>>? ingredients,
  }) => _exclusive(() async {
    service.requireCurrent();
    if (menu['sellingPriceBasis'] != 'per_serving' ||
        quantity < 1 ||
        quantity > 20) {
      throw const BusinessInsightsFailure('invalid-argument');
    }
    final original = buildBusinessSaleRequest(
      workspace: service.workspace,
      menuId: menu['menuId'] as String,
      menuName: menu['menuName'] as String,
      quantity: quantity,
      unitPrice: businessMoneyLabel(
        menu['sellingPriceSen'] as int,
      ).substring(3),
      businessDate: malaysiaBusinessDate(DateTime.now()),
    );
    return _dispatch('record', {
      ...original,
      'registeredSale': {
        'version': menu['version'],
        if (ingredients != null) 'ingredients': jsonEncode(ingredients),
      },
    });
  });

  Future<BusinessJson> correct({
    required String originalEventId,
    required String reason,
  }) => _exclusive(() async {
    service.requireCurrent();

    final original = buildBusinessCorrectionRequest(
      workspace: service.workspace,
      originalEventId: originalEventId,
      reason: reason,
    );

    return _dispatch('correct', original);
  });

  Future<BusinessJson> _dispatch(
    String operation,
    BusinessJson original,
  ) async {
    service.requireCurrent();

    final revision = service.workspace.authorityRevision;

    final hash = await journal.claim(operation, original);

    try {
      _check(revision);

      // Exactly one dispatch after the atomic journal claim.
      // The response alone is insufficient to clear the journal.
      await service.transport.post(
        '/sales/$operation',
        original,
        requireEpisode: () => _check(revision),
      );
    } on BusinessInsightsFailure catch (failure) {
      if (!failure.outcomeUnknown) {
        await journal._clearResolved(hash);
        rethrow;
      }
      // A failed or malformed acknowledgement may still represent
      // a committed transaction. Never resend the mutation.
    }

    try {
      final receipt = await _observe(operation, original, hash, revision);

      if (receipt == null) {
        throw const BusinessInsightsFailure(
          'receipt-unknown',
          outcomeUnknown: true,
        );
      }

      return receipt;
    } catch (_) {
      throw const BusinessInsightsFailure(
        'receipt-unresolved',
        outcomeUnknown: true,
      );
    }
  }

  Future<BusinessJson?> recoverPending({
    ({String menuId, int quantity, bool prepare})? registered,
  }) => _exclusive(() async {
    service.requireCurrent();

    final revision = service.workspace.authorityRevision;
    final pending = await journal.pending();

    _check(revision);

    if (pending == null) return null;

    final operation = pending.envelope['operation'] as String;
    final original = businessObject(pending.envelope['original']);

    if (registered != null) {
      final mode = original['registeredSale'];
      if (operation != 'record' ||
          mode is! Map ||
          original['menuId'] != registered.menuId ||
          original['quantity'] != registered.quantity ||
          mode.containsKey('ingredients') != registered.prepare) {
        return null;
      }
    }
    final receipt = await _observe(operation, original, pending.hash, revision);

    if (receipt == null) {
      throw const BusinessInsightsFailure(
        'receipt-unknown',
        outcomeUnknown: true,
      );
    }

    return receipt;
  });

  Future<BusinessJson?> _observe(
    String operation,
    BusinessJson original,
    String hash,
    int revision,
  ) async {
    _check(revision);

    final status = await service.transport.post('/sales/status', {
      'operation': operation,
      'original': original,
    }, requireEpisode: () => _check(revision));

    _check(revision);

    if (status['schemaVersion'] != 1) {
      throw const FormatException('Invalid receipt schema.');
    }

    if (status['status'] == 'unknown') {
      if (status.length != 2) {
        throw const FormatException('Invalid unknown receipt.');
      }

      // Unknown is not proof that the transaction did not commit.
      return null;
    }

    if (status['status'] != 'committed' || status.length != 3) {
      throw const FormatException('Invalid receipt status.');
    }

    final receipt = validateBusinessSaleReceipt(
      status['result'],
      operation,
      original,
      includeFinancials: service.workspace.isOwner,
    );

    if (receipt['replayed'] != true) {
      throw const FormatException('Invalid observed receipt.');
    }

    _check(revision);

    await journal._clearResolved(hash);

    _check(revision);

    return receipt;
  }
}

/// Validate the canonical server receipt against its original operation.
BusinessJson validateWorkspaceMenuReceipt(
  Object? raw,
  String operation,
  BusinessJson original,
) {
  const operations = {'create', 'update', 'archive', 'restore'};
  const fields = {
    'schemaVersion',
    'menuId',
    'cafeId',
    'version',
    'state',
    'replayed',
  };

  if (!operations.contains(operation)) {
    throw const FormatException('Invalid Menu operation.');
  }

  final receipt = businessObject(raw);
  final menuId = receipt['menuId'];
  final cafeId = receipt['cafeId'];
  final version = receipt['version'];
  final state = receipt['state'];

  if (receipt.length != fields.length ||
      !receipt.keys.every(fields.contains) ||
      receipt['schemaVersion'] != 1 ||
      menuId is! String ||
      menuId.isEmpty ||
      menuId.length > 123 ||
      menuId.contains('/') ||
      menuId.contains('%') ||
      menuId == '.' ||
      menuId == '..' ||
      RegExp(r'^__.*__$').hasMatch(menuId) ||
      cafeId is! String ||
      cafeId.isEmpty ||
      cafeId != original['expectedCafeId'] ||
      version is! int ||
      version < 1 ||
      version > 9007199254740991 ||
      receipt['replayed'] is! bool ||
      !const {'active', 'archived'}.contains(state)) {
    throw const FormatException('Invalid Menu receipt.');
  }

  if (operation == 'create') {
    if (version != 1 || state != 'active') {
      throw const FormatException('Invalid Menu creation receipt.');
    }
  } else {
    final expectedVersion = original['expectedVersion'];

    if (expectedVersion is! int ||
        expectedVersion < 1 ||
        expectedVersion >= 9007199254740991 ||
        version != expectedVersion + 1 ||
        menuId != original['menuId']) {
      throw const FormatException('Invalid Menu receipt version.');
    }

    if ((operation == 'archive' && state != 'archived') ||
        (operation == 'restore' && state != 'active')) {
      throw const FormatException('Invalid Menu lifecycle receipt.');
    }
  }

  return receipt;
}

/// Read-only recovery for previously claimed Workspace Menu mutations.
/// An unknown receipt never grants permission to replay a mutation.
class WorkspaceMenuCoordinator {
  final BusinessInsightsService service;
  final WorkspaceMenuJournal journal;
  late final _photoJournal = WorkspaceMenuJournal(
    store: journal.store,
    projectId: journal.projectId,
    workspace: journal.workspace,
    photos: true,
  );
  bool _photoBusy = false;

  bool _busy = false;

  WorkspaceMenuCoordinator({required this.service, required this.journal}) {
    if (!identical(service.workspace, journal.workspace)) {
      throw ArgumentError('Menu journal workspace mismatch.');
    }
  }

  bool get isBusy => _busy;

  void _check(int revision) {
    service.requireCurrent();

    if (!service.workspace.isOwner ||
        service.workspace.authorityRevision != revision) {
      throw const BusinessInsightsFailure('session');
    }
  }

  Future<bool> hasPendingPhoto() async {
    final revision = service.workspace.authorityRevision;
    _check(revision);
    final pending = await _photoJournal.pending();
    _check(revision);
    return pending != null;
  }

  Future<BusinessJson?> reconcilePhoto() => _photoOperation((check) async {
    final pending = await _photoJournal.pending();
    if (pending == null) return null;
    final request = businessObject(pending.envelope['original']);
    final reply = await service.transport.post(
      '/workspace-menu/photo-reconcile',
      request,
      requireEpisode: check,
    );
    _validatePhotoReceipt(reply, request);
    check();
    await _photoJournal.clearResolved(pending.hash);
    check();
    return reply;
  });

  Future<BusinessJson> mutatePhoto({
    required String menuId,
    required int expectedVersion,
    required int photoVersion,
    required Uint8List? thumbnail,
  }) => _photoOperation((check) async {
    if (thumbnail != null &&
        (thumbnail.isEmpty ||
            thumbnail.length > ProfilePhotoProcessor.maxMenuPhotoBytes)) {
      throw const BusinessInsightsFailure('too-large');
    }
    final jpeg = thumbnail == null ? null : base64Encode(thumbnail);
    String? digest;
    if (jpeg != null) {
      // Keep each native digest call within the existing journal bridge limit.
      final parts = StringBuffer('menu-photo-jpeg-v1:');
      for (var offset = 0; offset < jpeg.length; offset += 16000) {
        parts.write(
          await journal.store.sha256(
            jpeg.substring(offset, min(offset + 16000, jpeg.length)),
          ),
        );
        check();
      }
      digest = await journal.store.sha256(parts.toString());
    }
    check();
    final request = <String, Object?>{
      'expectedCafeId': service.workspace.cafeId,
      'expectedMembershipGeneration': service.workspace.membershipGeneration,
      'menuId': menuId,
      'expectedVersion': expectedVersion,
      'photoVersion': photoVersion,
      'idempotencyKey': newBusinessOperationKey(),
      'contentHash': digest,
    };
    final hash = await _photoJournal.claim('photo', request);
    late final BusinessJson reply;
    try {
      check();
      reply = await service.transport.post('/workspace-menu/photo-write', {
        ...request,
        'jpeg': jpeg,
      }, requireEpisode: check);
    } on _DefinitiveSalesRejection {
      check();
      await _photoJournal.clearResolved(hash);
      rethrow;
    }
    _validatePhotoReceipt(reply, request);
    check();
    await _photoJournal.clearResolved(hash);
    check();
    return reply;
  });

  Future<T> _photoOperation<T>(Future<T> Function(void Function()) run) async {
    if (_photoBusy) throw const BusinessInsightsFailure('busy');
    final revision = service.workspace.authorityRevision;
    void check() => _check(revision);
    check();
    _photoBusy = true;
    try {
      return await run(check);
    } finally {
      _photoBusy = false;
    }
  }

  void _validatePhotoReceipt(BusinessJson reply, BusinessJson request) {
    final committed = reply['status'] == 'committed';
    if (reply['cafeId'] != request['expectedCafeId'] ||
        reply['menuId'] != request['menuId'] ||
        (!committed && reply['status'] != 'cancelled') ||
        (committed &&
            reply['hasCustomPhoto'] != (request['contentHash'] != null)) ||
        reply['photoVersion'] !=
            (request['photoVersion'] as int) + (committed ? 1 : 0)) {
      throw const BusinessInsightsFailure(
        'receipt-unresolved',
        outcomeUnknown: true,
      );
    }
  }

  /// Execute one explicitly requested Owner mutation.
  /// Recovery never replays the original write.
  Future<BusinessJson> mutate({
    required String operation,
    BusinessJson? configuration,
    String? menuId,
    int? expectedVersion,
  }) async {
    if (_busy) {
      throw const BusinessInsightsFailure('busy');
    }

    _busy = true;

    try {
      final revision = service.workspace.authorityRevision;
      _check(revision);

      if (!const {
        'create',
        'update',
        'archive',
        'restore',
      }.contains(operation)) {
        throw const FormatException('Invalid Menu operation.');
      }

      final creating = operation == 'create';
      final configuring = creating || operation == 'update';

      if (creating) {
        if (menuId != null || expectedVersion != null) {
          throw const FormatException('Unexpected Menu identity.');
        }
      } else {
        if (menuId == null ||
            menuId.isEmpty ||
            menuId.length > 123 ||
            menuId.contains('/') ||
            menuId.contains('%') ||
            menuId == '.' ||
            menuId == '..' ||
            RegExp(r'^__.*__$').hasMatch(menuId) ||
            expectedVersion == null ||
            expectedVersion < 1 ||
            expectedVersion >= 9007199254740991) {
          throw const FormatException('Invalid Menu identity.');
        }
      }

      final original = <String, Object?>{
        'expectedCafeId': service.workspace.cafeId,
        'expectedMembershipGeneration': service.workspace.membershipGeneration,
        'idempotencyKey': newBusinessOperationKey(),
      };

      if (!creating) {
        original['menuId'] = menuId;
        original['expectedVersion'] = expectedVersion;
      }

      if (configuring) {
        if (configuration == null) {
          throw const FormatException('Missing Menu configuration.');
        }

        original.addAll(_validateConfiguration(configuration));
      } else if (configuration != null) {
        throw const FormatException('Unexpected Menu configuration.');
      }

      // Detach all nested data before durable preparation.
      final request = businessObject(jsonDecode(jsonEncode(original)));

      if (utf8.encode(jsonEncode(request)).length > 8192) {
        throw const FormatException('Menu request too large.');
      }

      _check(revision);

      final hash = await journal.claim(operation, request);
      var dispatched = false;

      try {
        _check(revision);

        // Exactly one write attempt after the atomic journal claim.
        final response = await service.transport.post(
          '/workspace-menu/$operation',
          request,
          requireEpisode: () => _check(revision),
          beforeDispatch: () => dispatched = true,
        );

        validateWorkspaceMenuReceipt(response, operation, request);
      } on _DefinitiveSalesRejection {
        _check(revision);
        await journal.clearResolved(hash);
        _check(revision);
        rethrow;
      } catch (_) {
        if (creating && !dispatched) {
          // No create request reached the transport. Release only this claim
          // so the editor can retain the draft for an explicit retry.
          _check(revision);
          await journal.clearResolved(hash);
          _check(revision);
          rethrow;
        }
        // A transport or acknowledgement failure is not proof
        // that the transaction failed. Observe only.
      }

      try {
        return await _observeMutation(operation, request, hash, revision);
      } catch (_) {
        throw const BusinessInsightsFailure(
          'receipt-unresolved',
          outcomeUnknown: true,
        );
      }
    } finally {
      _busy = false;
    }
  }

  BusinessJson _validateConfiguration(BusinessJson value) {
    const allowed = {
      'menuName',
      'savedRecipeId',
      'photoId',
      'ingredientRequirements',
      'servingYield',
      'sellingPriceSen',
      'categoryId',
      'classificationId',
      'sellingPriceBasis',
    };

    if (!value.keys.every(allowed.contains)) {
      throw const FormatException('Invalid Menu configuration fields.');
    }

    final name = value['menuName'];
    final servings = value['servingYield'];
    final price = value['sellingPriceSen'];
    final categoryId = value['categoryId'];
    final priceBasis = value['sellingPriceBasis'];
    if (!const [null, 'food', 'beverage'].contains(categoryId) ||
        !_validMenuClassification(value['classificationId'], categoryId) ||
        !const [null, 'per_serving'].contains(priceBasis)) {
      throw const FormatException(
        'Invalid Menu category or selling price basis.',
      );
    }
    final requirements = value['ingredientRequirements'];

    if (name is! String ||
        name.trim().isEmpty ||
        name.trim().length > 120 ||
        servings is! int ||
        servings < 1 ||
        servings > 20 ||
        price is! int ||
        price < 0 ||
        price > 100000000 ||
        requirements is! List ||
        requirements.isEmpty ||
        requirements.length > 10) {
      throw const FormatException('Invalid Menu configuration.');
    }

    for (final field in ['savedRecipeId', 'photoId']) {
      final reference = value[field];

      if (reference != null &&
          (reference is! String ||
              reference.isEmpty ||
              reference.length > 128 ||
              reference.contains('/') ||
              reference.contains('%') ||
              reference == '.' ||
              reference == '..' ||
              RegExp(r'^__.*__$').hasMatch(reference))) {
        throw const FormatException('Invalid Menu reference.');
      }
    }

    final seen = <String>{};
    final validated = <BusinessJson>[];

    for (final raw in requirements) {
      final row = businessObject(raw);
      final itemId = row['itemId'];
      final unit = row['unit'];
      final quantity = row['quantity'];

      if (row.length != 3 ||
          itemId is! String ||
          itemId.isEmpty ||
          itemId.length > 128 ||
          itemId.contains('/') ||
          itemId.contains('%') ||
          itemId == '.' ||
          itemId == '..' ||
          RegExp(r'^__.*__$').hasMatch(itemId) ||
          !seen.add(itemId) ||
          !const {'g', 'kg', 'ml', 'L', 'pcs'}.contains(unit) ||
          quantity is! String ||
          quantity.length > 32 ||
          !RegExp(r'^\d+(?:\.\d+)?$').hasMatch(quantity)) {
        throw const FormatException('Invalid Menu ingredient.');
      }

      final parts = quantity.split('.');
      final precision = unit == 'kg' || unit == 'L' ? 3 : 0;
      final fraction = parts.length == 2
          ? parts[1].replaceFirst(RegExp(r'0+$'), '')
          : '';

      if (fraction.length > precision) {
        throw const FormatException('Invalid ingredient precision.');
      }

      final factor = BigInt.from(precision == 3 ? 1000 : 1);

      final base =
          BigInt.parse(parts.first) * factor +
          (fraction.isEmpty
              ? BigInt.zero
              : BigInt.parse(fraction.padRight(precision, '0')));

      if (base <= BigInt.zero || base > BigInt.from(9007199254740991)) {
        throw const FormatException('Invalid ingredient quantity.');
      }

      validated.add({'itemId': itemId, 'unit': unit, 'quantity': quantity});
    }

    return {
      'menuName': name.trim(),
      'savedRecipeId': value['savedRecipeId'],
      if (value.containsKey('photoId')) 'photoId': value['photoId'],
      'ingredientRequirements': validated,
      'servingYield': servings,
      'sellingPriceSen': price,
      if (value.containsKey('categoryId')) 'categoryId': categoryId,
      if (value.containsKey('classificationId'))
        'classificationId': value['classificationId'],
      if (value.containsKey('sellingPriceBasis'))
        'sellingPriceBasis': priceBasis,
    };
  }

  Future<BusinessJson> _observeMutation(
    String operation,
    BusinessJson original,
    String hash,
    int revision,
  ) async {
    _check(revision);

    final status = await service.transport.post('/workspace-menu/status', {
      'operation': operation,
      'original': original,
    }, requireEpisode: () => _check(revision));

    _check(revision);

    if (status['schemaVersion'] != 1) {
      throw const FormatException('Invalid Menu recovery schema.');
    }

    if (status['status'] == 'unknown' && status.length == 2) {
      throw const BusinessInsightsFailure(
        'receipt-unknown',
        outcomeUnknown: true,
      );
    }

    if (status['status'] != 'committed' || status.length != 3) {
      throw const FormatException('Invalid Menu recovery status.');
    }

    final receipt = validateWorkspaceMenuReceipt(
      status['result'],
      operation,
      original,
    );

    if (receipt['replayed'] != true) {
      throw const FormatException('Invalid observed Menu receipt.');
    }

    _check(revision);
    await journal.clearResolved(hash);
    _check(revision);

    return receipt;
  }

  Future<BusinessJson?> recoverPending() async {
    if (_busy) {
      throw const BusinessInsightsFailure('busy');
    }

    _busy = true;

    try {
      final revision = service.workspace.authorityRevision;
      _check(revision);

      final pending = await journal.pending();
      _check(revision);

      if (pending == null) {
        return null;
      }

      final envelope = pending.envelope;
      final operation = envelope['operation'];

      if (operation is! String ||
          !const {
            'create',
            'update',
            'archive',
            'restore',
          }.contains(operation) ||
          envelope.length != 2) {
        throw const FormatException('Invalid Menu recovery envelope.');
      }

      final original = businessObject(envelope['original']);

      if (original['expectedCafeId'] != service.workspace.cafeId ||
          original['expectedMembershipGeneration'] !=
              service.workspace.membershipGeneration) {
        throw const BusinessInsightsFailure('session');
      }

      return await _observeMutation(
        operation,
        original,
        pending.hash,
        revision,
      );
    } finally {
      _busy = false;
    }
  }
}

/// Local statistical forecasting over authorized monthly sales history.
/// No provider calls, storage writes or mutation dispatch.
class BusinessDemandForecast {
  final String menuId;
  final String menuName;
  final String model;
  final int observations;
  final int validationObservations;
  final double mae;
  final double rmse;
  final double? mape;
  final Map<String, double> daily;
  final Map<String, double> historical;

  BusinessDemandForecast({
    required this.menuId,
    required this.menuName,
    required this.model,
    required this.observations,
    required this.validationObservations,
    required this.mae,
    required this.rmse,
    required this.mape,
    required Map<String, double> daily,
    Map<String, double> historical = const {},
  }) : daily = Map.unmodifiable(daily),
       historical = Map.unmodifiable(historical);

  double get total => daily.values.fold<double>(0, (sum, value) => sum + value);
}

/// Compare already batch-ready forecast candidates without changing V45 demand.
int comparePreparationEvidence(
  BusinessDemandForecast a,
  BusinessDemandForecast b,
  String target, {
  required bool aNearExpiry,
  required bool bNearExpiry,
}) {
  final primary = b.total.compareTo(a.total);
  if (primary != 0) return primary;
  final targetDemand = b.daily[target]!.compareTo(a.daily[target]!);
  if (targetDemand != 0) return targetDemand;
  if (aNearExpiry != bNearExpiry) return aNearExpiry ? -1 : 1;
  return a.menuId.compareTo(b.menuId);
}

typedef _DemandPoint = ({int day, double quantity});

typedef _DemandPredictor =
    double? Function(List<_DemandPoint> history, int target);

typedef _DemandEvaluation = ({
  double mae,
  double rmse,
  double? mape,
  int count,
});

int? _demandDay(Object? value) {
  if (value is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
    return null;
  }

  final parsed = DateTime.tryParse('${value}T00:00:00Z');

  if (parsed == null || parsed.toIso8601String().substring(0, 10) != value) {
    return null;
  }

  return parsed.millisecondsSinceEpoch ~/ 86400000;
}

/// The current month cannot contain fourteen completed calendar days yet.
String? businessForecastPriorMonth(DateTime now) {
  final date = DateTime.parse(malaysiaBusinessDate(now));
  if (date.day > 14) return null;
  final prior = DateTime.utc(date.year, date.month, 0);
  return prior.toIso8601String().substring(0, 7);
}

String _demandDate(int day) => DateTime.fromMillisecondsSinceEpoch(
  day * 86400000,
  isUtc: true,
).toIso8601String().substring(0, 10);

double? _demandAverage(List<_DemandPoint> history, int target) {
  final recent = history
      .where((row) => row.day >= target - 7 && row.day < target)
      .toList(growable: false);

  if (recent.isEmpty) return null;

  return recent.fold<double>(0, (sum, row) => sum + row.quantity) /
      recent.length;
}

double? _demandRegression(List<_DemandPoint> history, int target) {
  if (history.length < 2) return null;

  final origin = history.first.day;
  final n = history.length;

  final meanX =
      history.fold<double>(0, (sum, row) => sum + row.day - origin) / n;

  final meanY = history.fold<double>(0, (sum, row) => sum + row.quantity) / n;

  var numerator = 0.0;
  var denominator = 0.0;

  for (final row in history) {
    final dx = row.day - origin - meanX;
    numerator += dx * (row.quantity - meanY);
    denominator += dx * dx;
  }

  if (denominator <= 0) return null;

  final prediction =
      meanY + numerator / denominator * (target - origin - meanX);

  if (!prediction.isFinite) return null;

  return forecast_math.max(0.0, prediction);
}

_DemandEvaluation? _evaluateDemand(
  List<_DemandPoint> points,
  _DemandPredictor predict,
) {
  final split = (points.length * 0.8).floor();

  var absolute = 0.0;
  var squared = 0.0;
  var percentage = 0.0;
  var hasZero = false;
  var count = 0;

  for (var i = split; i < points.length; i++) {
    final actual = points[i];
    final prediction = predict(points.sublist(0, i), actual.day);

    if (prediction == null || !prediction.isFinite) {
      return null;
    }

    final error = actual.quantity - prediction;

    absolute += error.abs();
    squared += error * error;

    if (actual.quantity == 0) {
      hasZero = true;
    } else {
      percentage += (error / actual.quantity).abs();
    }

    count++;
  }

  if (count == 0) return null;

  return (
    mae: absolute / count,
    rmse: forecast_math.sqrt(squared / count),
    mape: hasZero ? null : percentage / count * 100,
    count: count,
  );
}

/// Forecasts the next seven days using complete current-month coverage and
/// adjacent prior-month history early in the Malaysia business month.
/// Missing days are not zero demand. Fully reversed events are removed.
/// Invalid or incomplete event histories produce no forecasts.
List<BusinessDemandForecast> businessDemandForecasts(
  BusinessJson data, {
  DateTime? now,
  BusinessJson? previousMonth,
  bool useObservedOperatingDays = false,
}) {
  try {
    final instant = now ?? DateTime.now();
    final todayText = malaysiaBusinessDate(instant);
    final today = _demandDay(todayText);

    if (today == null || data['month'] != todayText.substring(0, 7)) {
      return const [];
    }

    final priorKey = businessForecastPriorMonth(instant);
    final snapshots = [data];
    if (priorKey != null && previousMonth != null) {
      final cafeId = data['cafeId'];
      if (cafeId is! String ||
          cafeId.isEmpty ||
          previousMonth['cafeId'] != cafeId ||
          previousMonth['month'] != priorKey) {
        return const [];
      }
      snapshots.add(previousMonth);
    }

    final events = <BusinessJson>[];
    for (final snapshot in snapshots) {
      final coverage = businessObject(snapshot['coverage']);
      final raw = snapshot['salesHistory'];
      if (coverage['salesComplete'] != true ||
          raw is! List ||
          raw.length > 1000) {
        return const [];
      }
      for (final value in raw) {
        final event = businessObject(value);
        final date = event['businessDate'];
        if (date is! String || !date.startsWith('${snapshot['month']}-')) {
          return const [];
        }
        events.add(event);
      }
    }

    final sales = <String, BusinessJson>{};
    final reversals = <BusinessJson>[];
    final seen = <String>{};

    for (final event in events) {
      final id = event['eventId'];
      final menu = event['menuId'];
      final name = event['menuName'];
      final date = event['businessDate'];
      final day = _demandDay(date);
      final quantity = event['quantity'];
      final revenue = event['revenueSen'];

      if (id is! String ||
          !RegExp(r'^[a-f0-9]{64}$').hasMatch(id) ||
          !seen.add(id) ||
          menu is! String ||
          menu.isEmpty ||
          menu.length > 128 ||
          name is! String ||
          name.trim().isEmpty ||
          name.length > 120 ||
          date is! String ||
          day == null ||
          day > today ||
          quantity is! int ||
          quantity == 0 ||
          quantity.abs() > 100000 ||
          revenue is! int) {
        return const [];
      }

      if (event['type'] == 'sale' &&
          quantity > 0 &&
          revenue >= 0 &&
          event['originalEventId'] == null) {
        sales[id] = event;
      } else if (event['type'] == 'reversal' && quantity < 0 && revenue <= 0) {
        reversals.add(event);
      } else {
        return const [];
      }
    }

    final reversed = <String>{};

    for (final reversal in reversals) {
      final originalId = reversal['originalEventId'];

      if (originalId is! String || !reversed.add(originalId)) {
        return const [];
      }

      final original = sales[originalId];

      if (original == null ||
          reversal['menuId'] != original['menuId'] ||
          reversal['businessDate'] != original['businessDate'] ||
          reversal['quantity'] != -(original['quantity'] as int) ||
          reversal['revenueSen'] != -(original['revenueSen'] as int)) {
        return const [];
      }
    }

    final grouped = <String, Map<int, double>>{};
    final names = <String, String>{};
    final latestEvents = <String, ({int day, String id})>{};
    final operatingDays = <int>{};

    for (final entry in sales.entries) {
      if (reversed.contains(entry.key)) continue;

      final event = entry.value;
      final day = _demandDay(event['businessDate'])!;

      // Do not train on today's unfinished sales.
      if (day >= today) continue;
      if (useObservedOperatingDays) operatingDays.add(day);

      final menuId = event['menuId'] as String;
      final name = event['menuName'] as String;
      final quantity = event['quantity'] as int;

      final days = grouped.putIfAbsent(menuId, () => {});
      days[day] = (days[day] ?? 0) + quantity;

      final latest = latestEvents[menuId];
      if (latest == null ||
          day > latest.day ||
          (day == latest.day && entry.key.compareTo(latest.id) > 0)) {
        latestEvents[menuId] = (day: day, id: entry.key);
        names[menuId] = name;
      }
    }

    final results = <BusinessDemandForecast>[];

    for (final entry in grouped.entries) {
      final days = entry.value;
      if (useObservedOperatingDays) {
        // The ledger cannot establish menu availability before its first sale.
        final firstSale = days.keys.reduce((a, b) => a < b ? a : b);
        for (final day in operatingDays) {
          if (day >= firstSale) days.putIfAbsent(day, () => 0);
        }
      }
      final points =
          days.entries
              .map<_DemandPoint>((row) => (day: row.key, quantity: row.value))
              .toList()
            ..sort((a, b) => a.day.compareTo(b.day));

      if (points.length < 14 || today - points.last.day > 7) {
        continue;
      }

      final average = _evaluateDemand(points, _demandAverage);
      final regression = _evaluateDemand(points, _demandRegression);

      // Both models must use the same validation observations.
      if (average == null || regression == null) continue;

      final useAverage =
          average.mae < regression.mae ||
          (average.mae == regression.mae && average.rmse <= regression.rmse);

      final evaluation = useAverage ? average : regression;

      final predictor = useAverage ? _demandAverage : _demandRegression;

      final history = List<_DemandPoint>.of(points);
      final daily = <String, double>{};
      var valid = true;

      // Start tomorrow, not at an old last-observed date.
      // Today's estimate bridges the recursive average only.
      for (var target = today; target <= today + 7; target++) {
        final predicted = predictor(history, target);

        if (predicted == null || !predicted.isFinite || predicted < 0) {
          valid = false;
          break;
        }

        if (target > today) {
          daily[_demandDate(target)] = predicted;
        }

        if (useAverage) {
          history.add((day: target, quantity: predicted));
        }
      }

      if (!valid || daily.length != 7) continue;

      results.add(
        BusinessDemandForecast(
          menuId: entry.key,
          menuName: names[entry.key]!,
          model: useAverage ? 'moving-average' : 'linear-regression',
          observations: points.length,
          validationObservations: evaluation.count,
          mae: evaluation.mae,
          rmse: evaluation.rmse,
          mape: evaluation.mape,
          daily: daily,
          historical: {
            for (final point in points) _demandDate(point.day): point.quantity,
          },
        ),
      );
    }

    results.sort((a, b) {
      final quantity = b.total.compareTo(a.total);
      return quantity != 0 ? quantity : a.menuId.compareTo(b.menuId);
    });

    return List.unmodifiable(results);
  } on FormatException {
    return const [];
  }
}
