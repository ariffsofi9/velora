import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../models/inventory_item.dart';
import '../screens/inventory/add_item/widgets_add/add_item_text_field.dart'
    show InventoryCatalog, InventoryCatalogItem;
import '../services/business_insights_service.dart';
import '../services/platform_journal_store.dart';
import '../services/workspace_session.dart';
import '../services/workspace_inventory_create_service.dart';
import 'inventory_quantity_codec.dart';

enum ImportField {
  type,
  ingredient,
  menu,
  name,
  ingredientCategory,
  menuCategory,
  category,
  quantity,
  unit,
  expiry,
  cost,
  purchaseQuantity,
  purchaseUnit,
  requirements,
  yield,
  price,
  priceBasis,
  sourceTransaction,
  businessDate,
  menuId,
  revenue,
}

enum ImportIssue {
  missing,
  invalid,
  duplicate,
  conflict,
  ambiguous,
  incompatible,
  unresolved,
  unconfirmed,
  unsafe,
}

enum ImportKind { ingredient, menu, sale }

typedef HistoricalImportPeriod = ({String source, String start, String end});

class ImportPreviewRow {
  const ImportPreviewRow(
    this.number,
    this.kind,
    this.values,
    this.issues,
    this.existing, {
    this.menuCategoryId,
    this.priceSen,
    this.confirmedPerServing = false,
    this.purchaseRate,
  });

  final int number;
  final ImportKind? kind;
  final Map<ImportField, String> values;
  final Set<ImportIssue> issues;
  final bool existing;
  final String? menuCategoryId;
  final int? priceSen;
  final bool confirmedPerServing;
  final IngredientPurchaseCost? purchaseRate;

  bool get valid => !issues.any(
    const {
      ImportIssue.missing,
      ImportIssue.invalid,
      ImportIssue.unsafe,
      ImportIssue.ambiguous,
      ImportIssue.incompatible,
      ImportIssue.unresolved,
      ImportIssue.duplicate,
      ImportIssue.conflict,
    }.contains,
  );
  bool get review => existing || issues.isNotEmpty;
}

class DatasetPreview {
  const DatasetPreview._(
    this.headers,
    this.mapping,
    this.rows,
    this._plan,
    this._blockedRows,
  );

  final DatasetRegistrationPlan _plan;
  final Map<int, String> _blockedRows;

  /// Qualifies the whole dataset. A rejected row never disappears from a plan.
  DatasetRegistrationPlan registrationPlan() {
    if (_blockedRows.isNotEmpty) throw DatasetPlanException._(_blockedRows);
    return _plan;
  }

  static const maxBytes = 256 * 1024;
  static const maxRows = 500;
  static const maxColumns = 24;
  static const maxCell = 4096;

  final List<String> headers;
  final List<ImportField?> mapping;
  final List<ImportPreviewRow> rows;

  static const _headers = <ImportField, List<String>>{
    ImportField.type: ['type', 'record type', 'jenis', 'jenis rekod'],
    ImportField.ingredient: [
      'ingredient',
      'ingredient name',
      'item name',
      'nama bahan',
      'nama item',
    ],
    ImportField.menu: [
      'menu',
      'menu name',
      'dish name',
      'nama menu',
      'nama hidangan',
    ],
    ImportField.name: ['name', 'nama'],
    ImportField.ingredientCategory: [
      'ingredient category',
      'inventory category',
      'kategori bahan',
      'kategori item',
    ],
    ImportField.menuCategory: ['menu category', 'kategori menu'],
    ImportField.category: ['category', 'kategori'],
    ImportField.quantity: [
      'quantity',
      'stock',
      'stock quantity',
      'kuantiti',
      'kuantiti stok',
    ],
    ImportField.unit: ['unit', 'stock unit', 'unit stok'],
    ImportField.expiry: [
      'expiry',
      'expiry date',
      'expiration date',
      'tarikh luput',
    ],
    ImportField.cost: [
      'purchase cost',
      'purchase cost rm',
      'ingredient cost',
      'kos belian',
      'kos belian rm',
    ],
    ImportField.purchaseQuantity: ['purchase quantity', 'kuantiti belian'],
    ImportField.purchaseUnit: ['purchase unit', 'unit belian'],
    ImportField.requirements: [
      'ingredient requirements',
      'ingredients',
      'bahan diperlukan',
      'keperluan bahan',
    ],
    ImportField.yield: [
      'serving yield',
      'servings',
      'yield',
      'jumlah hidangan',
      'hasil hidangan',
    ],
    ImportField.price: [
      'selling price',
      'selling price rm',
      'price',
      'harga jualan',
      'harga jualan rm',
    ],
    ImportField.priceBasis: [
      'price basis',
      'selling price basis',
      'asas harga',
      'asas harga jualan',
    ],
  };

  static String _key(String input) =>
      input.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');
  static String _header(String input) =>
      _key(input.replaceAll(RegExp(r'[^a-zA-Z0-9]+'), ' '));
  static bool _unsafe(String cell) =>
      RegExp(r'^[=+@-]').hasMatch(cell.trimLeft());
  static String _unit(String raw) => switch (_key(raw)) {
    'kg' || 'kilogram' => 'kg',
    'g' || 'gram' => 'g',
    'l' || 'litre' || 'liter' => 'L',
    'ml' || 'millilitre' || 'mililiter' => 'ml',
    'pcs' || 'piece' || 'pieces' || 'unit' || 'biji' => 'pcs',
    _ => throw const FormatException('unit'),
  };

  static DatasetPreview read(
    Uint8List bytes, {
    required Iterable<InventoryItem> inventory,
    required Iterable<({String name, int priceSen, String? priceBasis})> menus,
    InventoryCatalog? catalog,
  }) {
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const FormatException('size');
    }
    final content = utf8.decode(bytes);
    if (RegExp(
      r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F\u202A-\u202E\u2066-\u2069]',
    ).hasMatch(content)) {
      throw const FormatException('encoding');
    }
    final parsed = _parse(
      content.startsWith('\uFEFF') ? content.substring(1) : content,
    );
    if (parsed.length < 2) throw const FormatException('empty');
    final headers = parsed.first.$2;
    if (headers.any((value) => value.trim().isEmpty || _unsafe(value))) {
      throw const FormatException('headers');
    }
    final names = <String, ImportField>{
      for (final entry in _headers.entries)
        for (final alias in entry.value) alias: entry.key,
    };
    final mapping = headers.map((name) => names[_header(name)]).toList();
    final mapped = mapping.nonNulls.toList();
    if (mapped.length != mapped.toSet().length ||
        !mapped.any(
          const {
            ImportField.ingredient,
            ImportField.menu,
            ImportField.name,
          }.contains,
        )) {
      throw const FormatException('headers');
    }

    // Smart Menu also treats the two canonical catalog display names as
    // identity evidence. Broad search aliases are review candidates only.
    final canonical = <String, Set<String>>{};
    final aliases = <String, Set<String>>{};
    for (final item in catalog?.items ?? const <InventoryCatalogItem>[]) {
      for (final name in [item.name, item.nameMs]) {
        canonical.putIfAbsent(_key(name), () => {}).add(item.id);
      }
      for (final name in item.aliases) {
        aliases.putIfAbsent(_key(name), () => {}).add(item.id);
      }
    }
    String identity(String name) {
      final id = canonical[_key(name)];
      return id != null && id.length == 1
          ? 'catalog:${id.single}'
          : 'name:${_key(name)}';
    }

    final byIngredient = <String, List<InventoryItem>>{};
    for (final item in inventory) {
      byIngredient.putIfAbsent(identity(item.name), () => []).add(item);
    }
    final byMenu =
        <String, List<({String name, int priceSen, String? priceBasis})>>{};
    for (final menu in menus) {
      byMenu.putIfAbsent(_key(menu.name), () => []).add(menu);
    }
    final drafts = <_ImportDraft>[];
    final duplicates = <(ImportKind, String), List<_ImportDraft>>{};
    for (final (number, cells) in parsed.skip(1)) {
      if (cells.length != mapping.length) {
        throw const FormatException('columns');
      }
      final values = <ImportField, String>{
        for (var i = 0; i < cells.length; i++) ?mapping[i]: cells[i].trim(),
      };
      final draft = _ImportDraft(number, values);
      drafts.add(draft);
      if (cells.any(_unsafe)) {
        draft.issues.add(ImportIssue.unsafe);
        continue;
      }
      draft.identify();
      final kind = draft.kind;
      if (kind == null || draft.name.isEmpty) continue;
      if (kind == ImportKind.ingredient) {
        final key = identity(draft.name);
        duplicates.putIfAbsent((kind, key), () => []).add(draft);
        draft.validateIngredient();
        final matches = byIngredient[key] ?? const [];
        draft.existing = matches.isNotEmpty;
        if (matches.length > 1) draft.issues.add(ImportIssue.ambiguous);
        if (matches.length == 1) {
          final item = matches.single;
          draft.existingItem = item;
          if (item.isArchived) draft.issues.add(ImportIssue.unconfirmed);
          if (draft.unit != null) {
            try {
              if (InventoryQuantityCodec.baseUnit(item.unit) !=
                  InventoryQuantityCodec.baseUnit(draft.unit!)) {
                draft.issues.add(ImportIssue.incompatible);
              } else if (draft.stockBase !=
                  InventoryQuantityCodec.fromLegacyQuantity(
                    item.quantity,
                    item.unit,
                  )) {
                draft.issues.add(ImportIssue.conflict);
              }
            } on FormatException {
              draft.issues.add(ImportIssue.incompatible);
            }
          }
        } else if (matches.isEmpty &&
            (aliases[_key(draft.name)] ?? const {}).any(
              (id) => byIngredient.containsKey('catalog:$id'),
            )) {
          draft.issues.add(ImportIssue.unconfirmed);
        }
      } else {
        final key = _key(draft.name);
        duplicates.putIfAbsent((kind, key), () => []).add(draft);
        final matches = byMenu[key] ?? const [];
        draft.existing = matches.isNotEmpty;
        if (matches.length > 1) draft.issues.add(ImportIssue.ambiguous);
        draft.validateMenu();
        if (matches.length == 1 &&
            draft.priceSen != null &&
            matches.single.priceSen != draft.priceSen) {
          draft.issues.add(ImportIssue.conflict);
        }
      }
    }

    for (final group in duplicates.values.where((rows) => rows.length > 1)) {
      final first = group.first;
      final differs = group.skip(1).any(first.conflictsWith);
      for (final row in group) {
        row.issues.add(ImportIssue.duplicate);
        if (differs) row.issues.add(ImportIssue.conflict);
      }
    }

    for (final menu in drafts.where((row) => row.kind == ImportKind.menu)) {
      final seen = <String>{};
      for (final requirement
          in menu.value(ImportField.requirements).split(';')) {
        if (requirement.trim().isEmpty &&
            menu.value(ImportField.requirements).isEmpty) {
          break;
        }
        final parts = requirement
            .split(':')
            .map((value) => value.trim())
            .toList();
        if (parts.length != 3 || parts.first.isEmpty || parts.any(_unsafe)) {
          menu.issues.add(ImportIssue.invalid);
          continue;
        }
        final id = identity(parts.first);
        if (!seen.add(id) || seen.length > 10) {
          menu.issues.add(ImportIssue.invalid);
          continue;
        }
        try {
          final unit = _unit(parts[2]);
          InventoryQuantityCodec.recipeRequirementBase(
            parts[1],
            unit,
            menu.servings ?? 1,
          );
          final existing = byIngredient[id] ?? const [];
          final uploaded = duplicates[(ImportKind.ingredient, id)] ?? const [];
          if (existing.length > 1 || uploaded.length > 1) {
            menu.issues.add(ImportIssue.ambiguous);
            continue;
          }
          final item = existing.singleOrNull;
          final row = uploaded.singleOrNull;
          final matched = item != null && !item.isArchived
              ? item.unit
              : item == null && row?.issues.isEmpty == true
              ? row?.unit
              : null;
          if (matched == null) {
            menu.issues.add(ImportIssue.unresolved);
          } else if (InventoryQuantityCodec.baseUnit(matched) !=
              InventoryQuantityCodec.baseUnit(unit)) {
            menu.issues.add(ImportIssue.incompatible);
          } else if (row != null && row.issues.isNotEmpty) {
            menu.issues.add(ImportIssue.unconfirmed);
          } else {
            menu.links.add((
              item: item,
              newRow: item == null ? row?.number : null,
              unit: unit,
              quantity: parts[1],
            ));
          }
        } on FormatException {
          menu.issues.add(ImportIssue.invalid);
        }
      }
    }

    final (plan, blocked) = _qualifyPlan(drafts);
    return DatasetPreview._(
      List.unmodifiable(headers),
      List.unmodifiable(mapping),
      List.unmodifiable(
        drafts.map(
          (row) => ImportPreviewRow(
            row.number,
            row.kind,
            Map.unmodifiable(row.values),
            Set.unmodifiable(row.issues),
            row.existing,
            menuCategoryId: row.menuCategoryId,
            priceSen: row.priceSen,
            confirmedPerServing: row.confirmedPerServing,
            purchaseRate: row.purchaseRate,
          ),
        ),
      ),
      plan,
      blocked,
    );
  }

  static DatasetPreview readHistoricalSales(
    Uint8List bytes, {
    required HistoricalImportPeriod period,
    required Iterable<({String id, String name})> menus,
    DateTime? now,
  }) {
    final today = malaysiaBusinessDate(now ?? DateTime.now());
    bool date(String value) {
      final parsed = DateTime.tryParse('${value}T00:00:00Z');
      return parsed != null &&
          value.length == 10 &&
          parsed.toIso8601String().substring(0, 10) == value &&
          value.compareTo(today) <= 0;
    }

    if (!RegExp(r'^[a-z0-9][a-z0-9._-]{0,63}$').hasMatch(period.source) ||
        !date(period.start) ||
        !date(period.end) ||
        period.start.compareTo(period.end) > 0) {
      throw const FormatException('historical-period');
    }
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const FormatException('size');
    }
    final content = utf8.decode(bytes);
    if (RegExp(
      r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F\u202A-\u202E\u2066-\u2069]',
    ).hasMatch(content)) {
      throw const FormatException('encoding');
    }
    final parsed = _parse(
      content.startsWith('\uFEFF') ? content.substring(1) : content,
    );
    if (parsed.length < 2) throw const FormatException('empty');
    final headers = parsed.first.$2;
    const aliases = {
      'source transaction id': ImportField.sourceTransaction,
      'id transaksi sumber': ImportField.sourceTransaction,
      'business date': ImportField.businessDate,
      'tarikh perniagaan': ImportField.businessDate,
      'menu id': ImportField.menuId,
      'id menu': ImportField.menuId,
      'menu name': ImportField.menu,
      'nama menu': ImportField.menu,
      'quantity': ImportField.quantity,
      'kuantiti': ImportField.quantity,
      'unit price': ImportField.price,
      'harga seunit': ImportField.price,
      'revenue': ImportField.revenue,
      'hasil jualan': ImportField.revenue,
    };
    final mapping = headers.map((name) => aliases[_header(name)]).toList();
    final mapped = mapping.nonNulls.toSet();
    if (mapping.contains(null) ||
        mapped.length != mapping.length ||
        !mapped.containsAll({
          ImportField.sourceTransaction,
          ImportField.businessDate,
          ImportField.quantity,
        }) ||
        (!mapped.contains(ImportField.menuId) &&
            !mapped.contains(ImportField.menu)) ||
        (!mapped.contains(ImportField.price) &&
            !mapped.contains(ImportField.revenue))) {
      throw const FormatException('headers');
    }
    final matchesByName = <String, List<String>>{};
    final matchesById = <String, String>{};
    for (final menu in menus) {
      matchesById[menu.id] = _key(menu.name);
      matchesByName.putIfAbsent(_key(menu.name), () => []).add(menu.id);
    }
    final rows = <ImportPreviewRow>[];
    final valid = <({int row, BusinessJson payload})>[];
    final seen = <String, int>{};
    final duplicates = <int>{};
    for (final (number, cells) in parsed.skip(1)) {
      if (cells.length != mapping.length) {
        throw const FormatException('columns');
      }
      final values = {
        for (var i = 0; i < mapping.length; i++) mapping[i]!: cells[i].trim(),
      };
      final issues = <ImportIssue>{};
      final sourceId = values[ImportField.sourceTransaction]!;
      if (seen[sourceId] case final previous?) {
        duplicates.addAll([previous, number]);
      }
      seen[sourceId] = number;
      final menuName = values[ImportField.menu] ?? '';
      final requestedId = values[ImportField.menuId] ?? '';
      final names = matchesByName[_key(menuName)] ?? const [];
      final String? menuId;
      if (requestedId.isNotEmpty) {
        menuId =
            matchesById.containsKey(requestedId) &&
                (menuName.isEmpty || matchesById[requestedId] == _key(menuName))
            ? requestedId
            : null;
      } else {
        menuId = names.length == 1 ? names.single : null;
      }
      if (menuId == null) {
        issues.add(
          requestedId.isEmpty && names.length > 1
              ? ImportIssue.ambiguous
              : ImportIssue.unresolved,
        );
      }
      if (values.values.any(_unsafe)) issues.add(ImportIssue.unsafe);
      try {
        final day = values[ImportField.businessDate]!;
        final amount = values[ImportField.quantity]!;
        final quantity = int.tryParse(amount);
        final price = values[ImportField.price] ?? '';
        final revenue = values[ImportField.revenue] ?? '';
        if (!date(day) ||
            !RegExp(r'^[0-9]+$').hasMatch(amount) ||
            quantity == null ||
            quantity < 1 ||
            quantity > 100000 ||
            !RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:-]{0,99}$').hasMatch(sourceId) ||
            day.compareTo(period.start) < 0 ||
            day.compareTo(period.end) > 0 ||
            (price.isEmpty && revenue.isEmpty)) {
          throw const FormatException('historical-sale');
        }

        int totalSen(String value) {
          if (!RegExp(r'^\d{1,14}(?:\.\d{1,2})?$').hasMatch(value)) {
            throw const FormatException('historical-revenue');
          }
          final parts = value.split('.');
          return int.parse(parts.first) * 100 +
              (parts.length == 2 ? int.parse(parts.last.padRight(2, '0')) : 0);
        }

        final total = revenue.isEmpty ? null : totalSen(revenue);
        final unit = price.isEmpty
            ? total! ~/ quantity
            : businessMoneySen(price);
        if (unit > 100000000 || (total != null && total != unit * quantity)) {
          throw const FormatException('historical-revenue');
        }
        if (issues.isEmpty && menuId != null) {
          valid.add((
            row: number,
            payload: Map.unmodifiable({
              'sourceId': sourceId,
              'menuId': menuId,
              'businessDate': day,
              'quantity': quantity,
              'unitPriceSen': unit,
            }),
          ));
        }
      } on FormatException {
        issues.add(ImportIssue.invalid);
      }
      rows.add(
        ImportPreviewRow(
          number,
          ImportKind.sale,
          Map.unmodifiable(values),
          Set.unmodifiable(issues),
          false,
        ),
      );
    }
    final reviewed = [
      for (final row in rows)
        if (duplicates.contains(row.number))
          ImportPreviewRow(
            row.number,
            row.kind,
            row.values,
            Set.unmodifiable({...row.issues, ImportIssue.duplicate}),
            row.existing,
          )
        else
          row,
    ];
    return DatasetPreview._(
      List.unmodifiable(headers),
      List.unmodifiable(mapping),
      List.unmodifiable(reviewed),
      DatasetRegistrationPlan._(
        existingIngredients: const {},
        newIngredients: const [],
        newMenus: const [],
        historicalSales: valid,
        period: period,
      ),
      Map.unmodifiable({
        for (final row in reviewed)
          if (!row.valid)
            row.number: row.issues.map((issue) => issue.name).join(', '),
      }),
    );
  }

  /// Routes a CSV to the historical parser without relaxing its validation.
  static bool isHistoricalCsv(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const FormatException('size');
    }
    final text = utf8.decode(bytes);
    final rows = _parse(
      text.startsWith('\uFEFF') ? text.substring(1) : text,
      headerOnly: true,
    );
    return rows.isNotEmpty &&
        rows.first.$2
            .map(_header)
            .any(
              (header) =>
                  header == 'source transaction id' ||
                  header == 'id transaksi sumber',
            );
  }

  static List<(int, List<String>)> _parse(
    String input, {
    bool headerOnly = false,
  }) {
    final rows = <(int, List<String>)>[];
    var row = <String>[];
    var cell = StringBuffer();
    var quoted = false;
    var closed = false;
    var line = 1;
    var recordLine = 1;
    void finishCell() {
      row.add(cell.toString());
      if (row.length > maxColumns) throw const FormatException('columns');
      cell = StringBuffer();
      closed = false;
    }

    void finishRow() {
      finishCell();
      if (row.length > 1 || row.single.trim().isNotEmpty) {
        rows.add((recordLine, row));
        if (rows.length > maxRows + 1) throw const FormatException('rows');
      }
      row = [];
    }

    for (var i = 0; i < input.length; i++) {
      final char = input[i];
      if (quoted && char == '"') {
        if (i + 1 < input.length && input[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          quoted = false;
          closed = true;
        }
      } else if (quoted) {
        cell.write(char);
        if (char == '\n' ||
            char == '\r' && (i + 1 == input.length || input[i + 1] != '\n')) {
          line++;
        }
      } else if (char == ',') {
        finishCell();
      } else if (char == '\n' || char == '\r') {
        if (char == '\r' && i + 1 < input.length && input[i + 1] == '\n') i++;
        finishRow();
        if (headerOnly && rows.isNotEmpty) return rows;
        recordLine = ++line;
      } else if (char == '"' && cell.isEmpty && !closed) {
        quoted = true;
      } else if (char == '"' || closed) {
        throw const FormatException('quotes');
      } else {
        cell.write(char);
      }
      if (cell.length > maxCell) throw const FormatException('cell');
    }
    if (quoted) throw const FormatException('quotes');
    if (row.isNotEmpty || cell.isNotEmpty || closed) finishRow();
    return rows;
  }
}

class DatasetPlanException implements Exception {
  DatasetPlanException._(Map<int, String> rows) : rows = Map.unmodifiable(rows);

  final Map<int, String> rows;
}

class DatasetRegistrationPlan {
  DatasetRegistrationPlan._({
    required Map<String, DatasetExistingIngredient> existingIngredients,
    required List<DatasetIngredientRegistration> newIngredients,
    required List<DatasetMenuRegistration> newMenus,
    List<({int row, BusinessJson payload})> historicalSales = const [],
    this.period,
  }) : existingIngredients = Map.unmodifiable(existingIngredients),
       newIngredients = List.unmodifiable(newIngredients),
       newMenus = List.unmodifiable(newMenus),
       historicalSales = List.unmodifiable(historicalSales);

  final Map<String, DatasetExistingIngredient> existingIngredients;
  final List<DatasetIngredientRegistration> newIngredients;
  final List<DatasetMenuRegistration> newMenus;
  final List<({int row, BusinessJson payload})> historicalSales;
  final HistoricalImportPeriod? period;

  Future<DatasetRegistrationPlan> withCatalogMenuPhotos(
    Future<String?> Function(String, Iterable<String>) match, {
    String? Function(String)? matchIngredient,
  }) async {
    final names = {
      for (final ingredient in newIngredients)
        ingredient.rowNumber: ingredient._configuration.name,
    };
    final menus = <DatasetMenuRegistration>[];
    for (final menu in newMenus) {
      final configuration = menu._configuration;
      final photo =
          configuration['photoId'] ??
          await match(
            configuration['menuName'] as String,
            menu.ingredients.map(
              (link) => link.existingItemId == null
                  ? names[link.newIngredientRow]!
                  : existingIngredients[link.existingItemId]!.name,
            ),
          );
      menus.add(
        DatasetMenuRegistration._(menu.rowNumber, {
          ...configuration,
          'photoId': photo,
        }, menu.ingredients),
      );
    }
    return DatasetRegistrationPlan._(
      existingIngredients: existingIngredients,
      newIngredients: [
        for (final row in newIngredients)
          DatasetIngredientRegistration._(
            row.rowNumber,
            row._configuration,
            photoReference: matchIngredient?.call(row._configuration.name),
          ),
      ],
      newMenus: menus,
      historicalSales: historicalSales,
      period: period,
    );
  }
}

typedef DatasetExistingIngredient = ({String itemId, String name, String unit});
typedef DatasetIngredientLink = ({
  String? existingItemId,
  int? newIngredientRow,
  String unit,
  String quantity,
});

class DatasetIngredientRegistration {
  const DatasetIngredientRegistration._(
    this.rowNumber,
    this._configuration, {
    this.photoReference,
  });

  final String? photoReference;

  /// Stable local dependency reference within this plan.
  final int rowNumber;
  final ({
    String name,
    String category,
    int quantity,
    String unit,
    DateTime expiryDate,
    Map<String, Object>? purchaseCost,
  })
  _configuration;

  WorkspaceInventoryCreateRequest createRequest(String operationKey) {
    if (!RegExp(r'^[A-Za-z0-9_-]{16,128}$').hasMatch(operationKey)) {
      throw DatasetPlanException._({rowNumber: 'invalid-operation-key'});
    }
    final config = _configuration;
    return WorkspaceInventoryCreateRequest(
      idempotencyKey: operationKey,
      name: config.name,
      category: config.category,
      quantity: config.quantity,
      unit: config.unit,
      expiryDate: config.expiryDate,
      purchaseCost: config.purchaseCost,
    );
  }
}

class DatasetMenuRegistration {
  DatasetMenuRegistration._(
    this.rowNumber,
    this._configuration,
    List<DatasetIngredientLink> links,
  ) : ingredients = List.unmodifiable(links);

  final int rowNumber;
  final BusinessJson _configuration;
  final List<DatasetIngredientLink> ingredients;

  /// V44B.2 must supply authenticated, plan-bound committed receipts. An
  /// idempotent replay can legitimately return created=false for the same item.
  BusinessJson configurationWithReceipts(
    Map<int, WorkspaceInventoryCreateResult> receipts,
  ) {
    final ids = <String>{};
    final requirements = <BusinessJson>[];
    for (final ingredient in ingredients) {
      var id = ingredient.existingItemId;
      if (id == null) {
        final receipt = receipts[ingredient.newIngredientRow];
        if (receipt == null ||
            !RegExp(r'^item_[a-f0-9]{64}$').hasMatch(receipt.itemId)) {
          throw DatasetPlanException._({
            rowNumber: 'missing-or-invalid-ingredient-receipt',
          });
        }
        id = receipt.itemId;
      }
      if (!ids.add(id)) {
        throw DatasetPlanException._({
          rowNumber: 'duplicate-resolved-ingredient',
        });
      }
      requirements.add(
        Map.unmodifiable({
          'itemId': id,
          'quantity': ingredient.quantity,
          'unit': ingredient.unit,
        }),
      );
    }
    return Map.unmodifiable({
      ..._configuration,
      'ingredientRequirements': List.unmodifiable(requirements),
    });
  }
}

enum DatasetRowState {
  pending,
  committed,
  definitivelyRejected,
  outcomeUnknown,
  blockedDependency,
}

typedef DatasetRowOutcome = ({DatasetRowState state, String? createdId});

class DatasetImportResult {
  DatasetImportResult(
    this.datasetId,
    Map<int, DatasetRowOutcome> rows, {
    Set<int> observedRows = const {},
  }) : rows = Map.unmodifiable(rows),
       observedRows = Set.unmodifiable(observedRows);

  final Set<int> observedRows;

  final String datasetId;
  final Map<int, DatasetRowOutcome> rows;

  bool get completed =>
      rows.values.every((row) => row.state == DatasetRowState.committed);
  bool get partiallyCompleted =>
      !completed &&
      rows.values.any((row) => row.state == DatasetRowState.committed);
}

class ConfirmableDatasetImport {
  ConfirmableDatasetImport._(this._coordinator, this._revision, this._snapshot);

  final DatasetImportCoordinator _coordinator;
  final int _revision;
  final _DatasetImportSnapshot _snapshot;
}

typedef _DatasetImportRow = ({String key, int number, String kind});
typedef _DatasetImportReceipt = ({
  String datasetId,
  String operationKey,
  String status,
  String? createdId,
});

final _importDigest = RegExp(r'^[a-f0-9]{64}$');

class _DatasetImportSnapshot {
  _DatasetImportSnapshot(this.manifest, this.rows);
  final BusinessJson manifest;
  final List<_DatasetImportRow> rows;

  factory _DatasetImportSnapshot.fromPlan(DatasetRegistrationPlan plan) {
    if (plan.period case final period?) {
      return _DatasetImportSnapshot(
        {
          'period': {
            'source': period.source,
            'start': period.start,
            'end': period.end,
          },
          'historicalSales': [
            for (final row in plan.historicalSales) row.payload,
          ],
        },
        [
          for (final row in plan.historicalSales)
            (
              key: 'sale:${row.payload['sourceId']}',
              number: row.row,
              kind: 'sale',
            ),
        ],
      );
    }
    final names = <int, String>{};
    final ingredients = <BusinessJson>[];
    final menus = <BusinessJson>[];
    final rows = <_DatasetImportRow>[];

    for (final ingredient in plan.newIngredients) {
      final config = ingredient.createRequest('dataset-validation-v1');
      names[ingredient.rowNumber] = config.name;
      ingredients.add({
        'name': config.name,
        'category': config.category,
        'quantity': config.quantity,
        'unit': config.unit,
        'expiryDate': WorkspaceInventoryCreateRequest.canonicalUtcDate(
          config.expiryDate,
        ),
        'purchaseCost': ?config.purchaseCost,
        'imageUrl': ?ingredient.photoReference,
      });
      rows.add((
        key: 'ingredient:${config.name}',
        number: ingredient.rowNumber,
        kind: 'ingredient',
      ));
    }
    for (final menu in plan.newMenus) {
      final configuration = Map<String, Object?>.of(menu._configuration)
        ..remove('savedRecipeId');
      if (configuration['photoId'] == null) configuration.remove('photoId');
      menus.add({
        ...configuration,
        'ingredientRequirements': [
          for (final link in menu.ingredients)
            {
              if (link.existingItemId case final id?) ...{
                'itemId': id,
                'itemName': plan.existingIngredients[id]!.name,
                'itemUnit': plan.existingIngredients[id]!.unit,
              } else
                'ingredientName': names[link.newIngredientRow]!,
              'quantity': link.quantity,
              'unit': link.unit,
            },
        ],
      });
      rows.add((
        key: 'menu:${configuration['menuName']}',
        number: menu.rowNumber,
        kind: 'menu',
      ));
    }
    if (rows.isEmpty) throw const BusinessInsightsFailure('empty-import');
    return _DatasetImportSnapshot({
      'ingredients': ingredients,
      'menus': menus,
    }, rows);
  }

  String encode() => jsonEncode({
    'manifest': manifest,
    'rows': [
      for (final row in rows) [row.key, row.number, row.kind],
    ],
  });

  factory _DatasetImportSnapshot.decode(String encoded) {
    final stored = businessObject(jsonDecode(encoded));
    final rows = (stored['rows'] as List<Object?>).map((raw) {
      final row = raw as List<Object?>;
      final key = row[0] as String;
      final kind = row[2] as String;
      if (!const {'ingredient', 'menu', 'sale'}.contains(kind) ||
          !key.startsWith('$kind:')) {
        throw const FormatException('Import row.');
      }
      return (key: key, number: row[1] as int, kind: kind);
    }).toList();
    if (rows.isEmpty || rows.length > DatasetPreview.maxRows) {
      throw const FormatException('Import rows.');
    }
    return _DatasetImportSnapshot(businessObject(stored['manifest']), rows);
  }
}

/// Headless Owner coordinator. Bind at preview time while the validated
/// workspace snapshot is current. Explicit confirmation enables new rows.
/// Restart recovery loads the original snapshot and observes receipts only.
class DatasetImportCoordinator extends ChangeNotifier {
  DatasetImportCoordinator({
    required this.service,
    required this.journal,
    required this.projectId,
  });

  final BusinessInsightsService service;
  final TransactionalJournalEngine journal;
  final String projectId;
  bool _busy = false;
  int? _sessionRevision;
  bool _running = false;
  bool _registration = false;
  bool _cancelRequested = false;
  DatasetImportResult? _progress;
  Object? _error;

  bool get hasSession {
    final revision = _sessionRevision;
    if (revision == null) return false;
    try {
      _check(revision);
      return true;
    } on BusinessInsightsFailure {
      return false;
    }
  }

  bool get running => hasSession && _running;
  bool get canCancel => running && _registration && !_cancelRequested;
  bool get cancelled => hasSession && !_running && _cancelRequested;
  DatasetImportResult? get progress => hasSession ? _progress : null;
  Object? get error => hasSession ? _error : null;

  Future<DatasetImportResult?> startRegistration(
    ConfirmableDatasetImport plan,
  ) => _start(
    (progress) => confirm(plan, ownerConfirmed: true, onProgress: progress),
    registration: true,
  );

  Future<DatasetImportResult?> startRecovery(String datasetId) =>
      _start((progress) => recover(datasetId, onProgress: progress));

  Future<DatasetImportResult?> _start(
    Future<DatasetImportResult> Function(void Function(DatasetImportResult))
    run, {
    bool registration = false,
  }) async {
    final revision = _workspace.authorityRevision;
    _check(revision);
    if (_busy || hasSession) throw const BusinessInsightsFailure('busy');
    _sessionRevision = revision;
    _running = true;
    _registration = registration;
    _cancelRequested = false;
    _progress = null;
    _error = null;
    notifyListeners();
    try {
      _progress = await run((result) {
        _progress = result;
        notifyListeners();
      });
    } catch (error) {
      _error = error;
    } finally {
      _running = false;
      notifyListeners();
    }
    return _progress;
  }

  void requestCancel() {
    if (!canCancel) return;
    _check(_sessionRevision!);
    _cancelRequested = true;
    notifyListeners();
  }

  void acknowledge() {
    if (!hasSession || _running) return;
    _sessionRevision = null;
    _progress = null;
    _error = null;
    _cancelRequested = false;
    notifyListeners();
  }

  bool get _stopDispatch => _running && _registration && _cancelRequested;

  WorkspaceSession get _workspace => service.workspace;

  void _check(int revision) {
    service.requireCurrent();
    if (!_workspace.isOwner || _workspace.authorityRevision != revision) {
      throw const BusinessInsightsFailure('session');
    }
  }

  ConfirmableDatasetImport bind(DatasetRegistrationPlan plan) {
    final revision = _workspace.authorityRevision;
    _check(revision);
    final snapshot = _DatasetImportSnapshot.fromPlan(plan);
    _requireRequestSize(snapshot);
    return ConfirmableDatasetImport._(this, revision, snapshot);
  }

  void _requireRequestSize(_DatasetImportSnapshot snapshot) {
    final identifier = List.filled(64, '0').join();
    for (final row in snapshot.rows) {
      final body = {
        ..._request(snapshot, row),
        'datasetId': identifier,
        'operationKey': identifier,
      };
      if (utf8.encode(jsonEncode(body)).length >
          BusinessInsightsTransport.datasetRequestMaxBytes) {
        throw const BusinessInsightsFailure('too-large');
      }
    }
  }

  Future<DatasetImportResult> confirm(
    ConfirmableDatasetImport plan, {
    required bool ownerConfirmed,
    void Function(DatasetImportResult)? onProgress,
  }) async {
    if (!ownerConfirmed || !identical(plan._coordinator, this)) {
      throw const BusinessInsightsFailure('permission-denied');
    }
    if (_busy) throw const BusinessInsightsFailure('busy');
    _busy = true;
    try {
      final revision = plan._revision;
      _check(revision);
      final snapshot = plan._snapshot;
      final identity = await _observe(snapshot, snapshot.rows.first, revision);
      final root = _address(identity.datasetId);
      await _persistSnapshot(root, snapshot, revision);
      return await _run(
        snapshot,
        identity.datasetId,
        revision,
        execute: true,
        onProgress: onProgress,
      );
    } finally {
      _busy = false;
    }
  }

  Future<List<String>> savedImports() async {
    final revision = _workspace.authorityRevision;
    _check(revision);
    final prefix = _journalPrefix;
    final found = await journal.transaction((tx) async {
      final datasets = <String>[];
      String? cursor;
      while (true) {
        final page = await tx.scan(prefix, after: cursor, limit: 100);
        for (final address in page) {
          final suffix = address.substring(prefix.length).split('/');
          if (suffix.length == 2 &&
              suffix.last == 'snapshot' &&
              _importDigest.stringMatch(suffix.first) == suffix.first) {
            datasets.add(suffix.first);
          }
        }
        if (page.length < 100) break;
        cursor = page.last;
      }
      return List<String>.unmodifiable(datasets);
    });
    _check(revision);
    return found;
  }

  Future<DatasetImportResult> recover(
    String datasetId, {
    void Function(DatasetImportResult)? onProgress,
  }) async {
    if (_busy) throw const BusinessInsightsFailure('busy');
    _busy = true;
    try {
      final revision = _workspace.authorityRevision;
      _check(revision);
      final root = _address(datasetId);
      final snapshot = await journal.transaction((tx) async {
        final count = int.tryParse(
          (await tx.read('$root/snapshot') ?? '').toString(),
        );
        if (count == null || count < 1 || count > 100) {
          throw const BusinessInsightsFailure('import-snapshot-unavailable');
        }
        final encoded = StringBuffer();
        for (var index = 0; index < count; index++) {
          final part = await tx.read('$root/snapshot/$index');
          if (part is! String) throw const FormatException('Import snapshot.');
          encoded.write(part);
        }
        return _DatasetImportSnapshot.decode(encoded.toString());
      });
      _check(revision);
      return await _run(
        snapshot,
        datasetId,
        revision,
        execute: false,
        onProgress: onProgress,
      );
    } finally {
      _busy = false;
    }
  }

  String _address(String datasetId) {
    if (_importDigest.stringMatch(datasetId) != datasetId) {
      throw const FormatException('Import identity.');
    }
    return '$_journalPrefix$datasetId';
  }

  String get _journalPrefix {
    String segment(String value) =>
        base64Url.encode(utf8.encode(value)).replaceAll('=', '');
    return 'journal/1/${segment(projectId)}/${segment(_workspace.uid)}/'
        'dataset/${segment(_workspace.cafeId)}/${_workspace.membershipGeneration}/';
  }

  Future<void> _persistSnapshot(
    String root,
    _DatasetImportSnapshot snapshot,
    int revision,
  ) async {
    // Split at rune boundaries under the SQLite per-record bound.
    final parts = <String>[];
    var part = StringBuffer();
    var count = 0;
    for (final rune in snapshot.encode().runes) {
      part.writeCharCode(rune);
      if (++count == 3500) {
        parts.add(part.toString());
        part = StringBuffer();
        count = 0;
      }
    }
    if (count != 0) parts.add(part.toString());
    if (parts.length > 100) throw const BusinessInsightsFailure('too-large');
    await journal.transaction((tx) async {
      if (await tx.read('$root/snapshot') != null) return;
      for (var index = 0; index < parts.length; index++) {
        await tx.put('$root/snapshot/$index', parts[index]);
      }
      await tx.put('$root/snapshot', parts.length.toString());
      _check(revision);
    });
    _check(revision);
  }

  BusinessJson _request(
    _DatasetImportSnapshot snapshot,
    _DatasetImportRow row,
  ) => {
    ..._workspace.mutationData,
    'manifest': snapshot.manifest,
    'row': row.key,
  };

  Future<_DatasetImportReceipt> _observe(
    _DatasetImportSnapshot snapshot,
    _DatasetImportRow row,
    int revision,
  ) async {
    final response = await service.transport.post(
      '/dataset-import/status',
      _request(snapshot, row),
      requireEpisode: () => _check(revision),
    );
    _check(revision);
    return _receipt(response, row, observation: true);
  }

  _DatasetImportReceipt _receipt(
    BusinessJson response,
    _DatasetImportRow row, {
    required bool observation,
  }) {
    final datasetId = response['datasetId'];
    final key = response['operationKey'];
    final status = response['status'];
    final id = response['createdId'];
    if (response['schemaVersion'] != 1 ||
        response['kind'] != row.kind ||
        datasetId is! String ||
        _importDigest.stringMatch(datasetId) != datasetId ||
        key is! String ||
        _importDigest.stringMatch(key) != key ||
        status is! String ||
        !(observation
                ? const {'unknown', 'committed'}
                : const {'blocked-dependency', 'committed'})
            .contains(status) ||
        response.length != (status == 'committed' ? 6 : 5) ||
        (status == 'committed' &&
            (id is! String ||
                !_validDatasetItemId(id) ||
                (row.kind == 'ingredient' &&
                    !RegExp(r'^item_[a-f0-9]{64}$').hasMatch(id)) ||
                (row.kind == 'sale' && _importDigest.stringMatch(id) != id)))) {
      throw const FormatException('Invalid dataset receipt.');
    }
    return (
      datasetId: datasetId,
      operationKey: key,
      status: status,
      createdId: id as String?,
    );
  }

  Future<DatasetImportResult> _run(
    _DatasetImportSnapshot snapshot,
    String datasetId,
    int revision, {
    required bool execute,
    void Function(DatasetImportResult)? onProgress,
  }) async {
    final outcomes = <int, DatasetRowOutcome>{
      for (final row in snapshot.rows)
        row.number: (state: DatasetRowState.pending, createdId: null),
    };
    final root = _address(datasetId);
    final observedRows = <int>{};
    DatasetImportResult result() =>
        DatasetImportResult(datasetId, outcomes, observedRows: observedRows);
    void publish(int row, DatasetRowOutcome outcome) {
      outcomes[row] = outcome;
      onProgress?.call(result());
    }

    onProgress?.call(result());
    final committedIngredients = <String>{};
    final menus = {
      for (final raw
          in (snapshot.manifest['menus'] as List<Object?>? ?? const []))
        'menu:${businessObject(raw)['menuName']}': businessObject(raw),
    };
    for (final row in snapshot.rows) {
      _check(revision);
      if (execute && _stopDispatch) break;
      final observed = await _observe(snapshot, row, revision);
      if (observed.datasetId != datasetId) {
        throw const BusinessInsightsFailure('stale-import');
      }
      final key = observed.operationKey;
      final address = '$root/row/${key.substring(0, 2)}';
      if (observed.status == 'committed') {
        final outcome = (
          state: DatasetRowState.committed,
          createdId: observed.createdId,
        );
        await _saveOutcome(address, key, outcome, revision);
        observedRows.add(row.number);
        publish(row.number, outcome);
        if (row.kind == 'ingredient') committedIngredients.add(row.key);
        continue;
      }

      final menu = menus[row.key];
      if (menu != null) {
        final requirements = menu['ingredientRequirements'] as List<Object?>;
        if (requirements.any((raw) {
          final ingredient = businessObject(raw)['ingredientName'];
          return ingredient != null &&
              !committedIngredients.contains('ingredient:$ingredient');
        })) {
          publish(row.number, (
            state: DatasetRowState.blockedDependency,
            createdId: null,
          ));
          continue;
        }
      }

      final prior = await journal.transaction(
        (tx) async => (await _rowBucket(tx, address))[key],
      );
      _check(revision);
      final name = prior == null ? null : businessObject(prior)['state'];
      if ((prior != null && name != 'blockedDependency') || !execute) {
        // Even a locally committed row requires the authoritative receipt.
        publish(row.number, (
          state: switch (name) {
            'definitivelyRejected' => DatasetRowState.definitivelyRejected,
            'blockedDependency' => DatasetRowState.blockedDependency,
            null => DatasetRowState.pending,
            _ => DatasetRowState.outcomeUnknown,
          },
          createdId: null,
        ));
        continue;
      }
      // CAS commit precedes dispatch. Another local coordinator that loses
      // the CAS cannot dispatch; on restart this marker only permits reads.
      final claimed = await journal.transaction((tx) async {
        final bucket = await _rowBucket(tx, address);
        if (_stopDispatch) return false;
        final previous = bucket[key];
        if (previous != null &&
            businessObject(previous)['state'] != 'blockedDependency') {
          return false;
        }
        bucket[key] = {'state': 'dispatched'};
        await tx.put(address, jsonEncode(bucket));
        _check(revision);
        return true;
      });
      _check(revision);
      if (!claimed) {
        if (_stopDispatch) break;
        publish(row.number, (
          state: DatasetRowState.outcomeUnknown,
          createdId: null,
        ));
        continue;
      }
      DatasetRowOutcome outcome;
      try {
        final response = await service.transport.post(
          '/dataset-import/row',
          {
            ..._request(snapshot, row),
            'datasetId': datasetId,
            'operationKey': observed.operationKey,
          },
          requireEpisode: () => _check(revision),
          beforeDispatch: () {
            if (_stopDispatch) throw const BusinessInsightsFailure('cancelled');
          },
        );
        _check(revision);
        final receipt = _receipt(response, row, observation: false);
        if (receipt.datasetId != datasetId ||
            receipt.operationKey != observed.operationKey) {
          throw const FormatException('Dataset operation mismatch.');
        }
        outcome = (
          state: receipt.status == 'committed'
              ? DatasetRowState.committed
              : DatasetRowState.blockedDependency,
          createdId: receipt.createdId,
        );
      } on BusinessInsightsFailure catch (failure) {
        _check(revision);
        outcome = (
          state:
              !failure.outcomeUnknown &&
                  const {
                    'invalid-argument',
                    'permission-denied',
                    'failed-precondition',
                    'historical-period-conflict',
                    'historical-transaction-conflict',
                  }.contains(failure.code)
              ? DatasetRowState.definitivelyRejected
              : DatasetRowState.outcomeUnknown,
          createdId: null,
        );
      } on FormatException {
        _check(revision);
        outcome = (state: DatasetRowState.outcomeUnknown, createdId: null);
      }
      await _saveOutcome(address, key, outcome, revision);
      publish(row.number, outcome);
      if (row.kind == 'ingredient' &&
          outcome.state == DatasetRowState.committed) {
        committedIngredients.add(row.key);
      }
    }
    return result();
  }

  Future<Map<String, Object?>> _rowBucket(
    JournalStorageTransaction tx,
    String address,
  ) async {
    final raw = await tx.read(address);
    return raw == null ? {} : Map.of(businessObject(jsonDecode(raw as String)));
  }

  Future<void> _saveOutcome(
    String address,
    String key,
    DatasetRowOutcome outcome,
    int revision,
  ) async {
    _check(revision);
    await journal.transaction((tx) async {
      final bucket = await _rowBucket(tx, address);
      final previous = bucket[key];
      if (previous != null &&
          outcome.state != DatasetRowState.committed &&
          businessObject(previous)['state'] == 'committed') {
        return;
      }
      bucket[key] = {
        'state': outcome.state.name,
        'createdId': ?outcome.createdId,
      };
      await tx.put(address, jsonEncode(bucket));
      _check(revision);
    });
    _check(revision);
  }
}

bool _validDatasetItemId(String id) =>
    id.isNotEmpty &&
    id.length <= 128 &&
    id == id.trim() &&
    id != '.' &&
    id != '..' &&
    !RegExp(r'[/\\%\x00-\x1f\x7f-\x9f]|^__.*__$').hasMatch(id) &&
    utf8.decode(utf8.encode(id)) == id;

(DatasetRegistrationPlan, Map<int, String>) _qualifyPlan(
  List<_ImportDraft> drafts,
) {
  final existing = <String, DatasetExistingIngredient>{};
  final ingredients = <DatasetIngredientRegistration>[];
  final menus = <DatasetMenuRegistration>[];
  final blocked = <int, String>{};
  void keepExisting(InventoryItem item) {
    if (item.isArchived || !_validDatasetItemId(item.id)) {
      throw const FormatException('invalid-existing-ingredient');
    }
    existing[item.id] = (itemId: item.id, name: item.name, unit: item.unit);
  }

  for (final row in drafts) {
    if (row.issues.isNotEmpty || row.kind == null) {
      blocked[row.number] = row.issues.map((issue) => issue.name).join(', ');
      continue;
    }
    try {
      if (RegExp(r'[\x7f-\x9f]').hasMatch(row.name) ||
          (row.kind == ImportKind.ingredient &&
              RegExp(r'[\x7f-\x9f]').hasMatch(row.ingredientCategory))) {
        throw const FormatException('invalid-registration-text');
      }
      if (row.kind == ImportKind.ingredient) {
        if (row.existingItem case final item?) {
          keepExisting(item);
          continue;
        }
        final normalized = InventoryQuantityCodec.normalizeNewQuantity(
          row.value(ImportField.quantity),
          row.unit!,
        );
        final cost = row.purchaseRate;
        ingredients.add(
          DatasetIngredientRegistration._(row.number, (
            name: row.name.replaceAll(RegExp(r'\s+'), ' '),
            category: row.ingredientCategory.replaceAll(RegExp(r'\s+'), ' '),
            quantity: normalized.quantity,
            unit: normalized.unit,
            expiryDate: DateTime.parse(
              '${row.value(ImportField.expiry)}T00:00:00Z',
            ),
            purchaseCost: cost == null ? null : Map.unmodifiable(cost.toJson()),
          )),
        );
        continue;
      }
      if (row.existing) throw const FormatException('existing-menu');
      if (!row.confirmedPerServing) {
        throw const FormatException('unconfirmed-price-basis');
      }
      if (row.links.isEmpty || row.links.length > 10) {
        throw const FormatException('invalid-menu-ingredients');
      }
      final ids = <String>{};
      final links = <DatasetIngredientLink>[];
      for (final requirement in row.links) {
        final item = requirement.item;
        if (item != null) {
          keepExisting(item);
          if (!ids.add(item.id)) {
            throw const FormatException('duplicate-resolved-ingredient');
          }
        } else if (requirement.newRow == null) {
          throw const FormatException('unresolved-ingredient');
        }
        InventoryQuantityCodec.recipeRequirementBase(
          requirement.quantity,
          requirement.unit,
          20,
        );
        final parts = requirement.quantity.split('.');
        final fraction = parts.length == 2
            ? parts.last.replaceFirst(RegExp(r'0+$'), '')
            : '';
        final whole = int.parse(parts.first).toString();
        links.add((
          existingItemId: item?.id,
          newIngredientRow: requirement.newRow,
          unit: requirement.unit,
          quantity: fraction.isEmpty ? whole : '$whole.$fraction',
        ));
      }
      menus.add(
        DatasetMenuRegistration._(
          row.number,
          Map.unmodifiable({
            'menuName': row.name,
            'servingYield': row.servings!,
            'sellingPriceSen': row.priceSen!,
            'categoryId': row.menuCategoryId,
            'sellingPriceBasis': 'per_serving',
            'photoId': null,
            'savedRecipeId': null,
          }),
          links,
        ),
      );
    } on FormatException catch (error) {
      blocked[row.number] = error.message.toString();
    }
  }
  return (
    DatasetRegistrationPlan._(
      existingIngredients: existing,
      newIngredients: ingredients,
      newMenus: menus,
    ),
    Map.unmodifiable(blocked),
  );
}

class _ImportDraft {
  _ImportDraft(this.number, this.values);

  final int number;
  final Map<ImportField, String> values;
  final issues = <ImportIssue>{};
  ImportKind? kind;
  String name = '';
  String? unit;
  int? stockBase;
  int? servings;
  int? priceSen;
  String? menuCategoryId;
  bool confirmedPerServing = false;
  IngredientPurchaseCost? purchaseRate;
  bool existing = false;
  InventoryItem? existingItem;
  final links =
      <({InventoryItem? item, int? newRow, String unit, String quantity})>[];

  String value(ImportField field) => values[field] ?? '';

  bool conflictsWith(_ImportDraft other) {
    if (kind == ImportKind.menu) {
      return priceSen != other.priceSen ||
          confirmedPerServing != other.confirmedPerServing ||
          servings != other.servings ||
          menuCategoryId != other.menuCategoryId ||
          DatasetPreview._key(value(ImportField.requirements)) !=
              DatasetPreview._key(other.value(ImportField.requirements));
    }
    final thisUnit = unit;
    final otherUnit = other.unit;
    final sameDimension =
        thisUnit != null &&
        otherUnit != null &&
        InventoryQuantityCodec.baseUnit(thisUnit) ==
            InventoryQuantityCodec.baseUnit(otherUnit);
    final category = value(ImportField.ingredientCategory).isNotEmpty
        ? value(ImportField.ingredientCategory)
        : value(ImportField.category);
    final otherCategory = other.value(ImportField.ingredientCategory).isNotEmpty
        ? other.value(ImportField.ingredientCategory)
        : other.value(ImportField.category);
    final rate = purchaseRate;
    final otherRate = other.purchaseRate;
    return !sameDimension ||
        stockBase != other.stockBase ||
        DatasetPreview._key(category) != DatasetPreview._key(otherCategory) ||
        value(ImportField.expiry) != other.value(ImportField.expiry) ||
        rate?.amountSen != otherRate?.amountSen ||
        rate?.quantity != otherRate?.quantity ||
        rate?.unit != otherRate?.unit;
  }

  void identify() {
    final ingredient = value(ImportField.ingredient);
    final menu = value(ImportField.menu);
    final type = DatasetPreview._key(value(ImportField.type));
    final declared = switch (type) {
      'ingredient' || 'inventory' || 'bahan' || 'item' => ImportKind.ingredient,
      'menu' || 'dish' || 'hidangan' => ImportKind.menu,
      _ => null,
    };
    final ingredientFields = [
      ImportField.quantity,
      ImportField.unit,
      ImportField.expiry,
      ImportField.cost,
    ];
    final menuFields = [
      ImportField.requirements,
      ImportField.yield,
      ImportField.price,
    ];
    final stockData = ingredientFields.any((field) => value(field).isNotEmpty);
    final menuData = menuFields.any((field) => value(field).isNotEmpty);
    final inferred = ingredient.isNotEmpty
        ? ImportKind.ingredient
        : menu.isNotEmpty
        ? ImportKind.menu
        : stockData == menuData
        ? null
        : stockData
        ? ImportKind.ingredient
        : ImportKind.menu;
    if ((type.isNotEmpty && declared == null) ||
        (ingredient.isNotEmpty && menu.isNotEmpty) ||
        (stockData && menuData) ||
        (declared != null && inferred != null && inferred != declared)) {
      issues.add(ImportIssue.ambiguous);
      return;
    }
    kind = declared ?? inferred;
    name = ingredient.isNotEmpty
        ? ingredient
        : menu.isNotEmpty
        ? menu
        : value(ImportField.name);
    if (kind == null || name.isEmpty) issues.add(ImportIssue.missing);
    if (name.length > (kind == ImportKind.menu ? 120 : 100) ||
        name.contains(RegExp(r'[\r\n\t]'))) {
      issues.add(ImportIssue.invalid);
    }
  }

  void require(List<ImportField> fields) {
    if (fields.any((field) => value(field).isEmpty)) {
      issues.add(ImportIssue.missing);
    }
  }

  String get ingredientCategory =>
      value(ImportField.ingredientCategory).isNotEmpty
      ? value(ImportField.ingredientCategory)
      : value(ImportField.category);

  void validateIngredient() {
    require([ImportField.quantity, ImportField.unit, ImportField.expiry]);
    final category = value(ImportField.ingredientCategory).isNotEmpty
        ? value(ImportField.ingredientCategory)
        : value(ImportField.category);
    if (category.isEmpty) issues.add(ImportIssue.missing);
    if (category.length > 60) issues.add(ImportIssue.invalid);
    try {
      if (value(ImportField.unit).isNotEmpty) {
        unit = DatasetPreview._unit(value(ImportField.unit));
        if (value(ImportField.quantity).isNotEmpty) {
          stockBase = InventoryQuantityCodec.parse(
            value(ImportField.quantity),
            unit!,
          );
        }
      }
      final date = value(ImportField.expiry);
      if (date.isNotEmpty) {
        final parsed = DateTime.tryParse(date);
        if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) ||
            parsed == null ||
            parsed.year == 0 ||
            !parsed.toIso8601String().startsWith(date)) {
          throw const FormatException('expiry');
        }
      }
      final cost = [
        ImportField.cost,
        ImportField.purchaseQuantity,
        ImportField.purchaseUnit,
      ];
      if (cost.any((field) => value(field).isNotEmpty)) {
        require(cost);
        if (cost.every((field) => value(field).isNotEmpty)) {
          final rate = IngredientPurchaseCost.parse({
            'amountSen': businessMoneySen(value(ImportField.cost)),
            'quantity': value(ImportField.purchaseQuantity),
            'unit': DatasetPreview._unit(value(ImportField.purchaseUnit)),
          });
          if (unit != null &&
              InventoryQuantityCodec.baseUnit(rate.unit) !=
                  InventoryQuantityCodec.baseUnit(unit!)) {
            issues.add(ImportIssue.incompatible);
          } else {
            purchaseRate = rate;
          }
        }
      }
    } on FormatException {
      issues.add(ImportIssue.invalid);
    }
  }

  void validateMenu() {
    require([ImportField.requirements, ImportField.yield, ImportField.price]);
    final yieldText = value(ImportField.yield);
    servings = int.tryParse(yieldText);
    if (yieldText.isNotEmpty &&
        (servings == null || servings! < 1 || servings! > 20)) {
      issues.add(ImportIssue.invalid);
      servings = null;
    }
    try {
      if (value(ImportField.price).isNotEmpty) {
        priceSen = businessMoneySen(value(ImportField.price));
      }
    } on FormatException {
      issues.add(ImportIssue.invalid);
    }
    final basis = DatasetPreview._header(value(ImportField.priceBasis));
    confirmedPerServing =
        priceSen != null &&
        const ['per serving', 'setiap hidangan'].contains(basis);
    if (priceSen != null && !confirmedPerServing) {
      issues.add(ImportIssue.unconfirmed);
    }
    final category = DatasetPreview._key(
      value(ImportField.menuCategory).isNotEmpty
          ? value(ImportField.menuCategory)
          : value(ImportField.category),
    );
    menuCategoryId = switch (category) {
      'food' || 'makanan' => 'food',
      'beverage' || 'minuman' => 'beverage',
      _ => null,
    };
    if (menuCategoryId == null &&
        !const ['', 'unclassified', 'tiada kategori'].contains(category)) {
      issues.add(ImportIssue.unconfirmed);
    }
  }
}
