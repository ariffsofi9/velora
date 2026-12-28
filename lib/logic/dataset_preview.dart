import 'dart:async';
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
import 'dataset_workbook.dart';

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

  static bool isImportSourceIdentifier(String value) =>
      RegExp(r'^[a-z0-9][a-z0-9._-]{0,63}$').hasMatch(value);

  static bool _validHistoricalDate(String value, String today) {
    final parsed = DateTime.tryParse('${value}T00:00:00Z');
    return parsed != null &&
        value.length == 10 &&
        parsed.toIso8601String().substring(0, 10) == value &&
        value.compareTo(today) <= 0;
  }

  static void validateHistoricalPeriod(
    HistoricalImportPeriod period, {
    DateTime? now,
  }) {
    final today = malaysiaBusinessDate(now ?? DateTime.now());
    if (!isImportSourceIdentifier(period.source) ||
        !_validHistoricalDate(period.start, today) ||
        !_validHistoricalDate(period.end, today) ||
        period.start.compareTo(period.end) > 0) {
      throw const FormatException('historical-period');
    }
  }

  static HistoricalImportPeriod historicalPeriodForDates(
    String source,
    Iterable<String> dates, {
    DateTime? now,
  }) {
    final today = malaysiaBusinessDate(now ?? DateTime.now());
    String? start;
    String? end;
    for (final date in dates) {
      if (!_validHistoricalDate(date, today)) {
        throw const FormatException('historical-period');
      }
      if (start == null || date.compareTo(start) < 0) start = date;
      if (end == null || date.compareTo(end) > 0) end = date;
    }
    if (start == null || end == null) {
      throw const FormatException('empty');
    }
    final period = (source: source, start: start, end: end);
    validateHistoricalPeriod(period, now: now);
    return period;
  }

  static HistoricalImportPeriod historicalCsvPeriod(
    Uint8List bytes,
    String source,
  ) {
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const FormatException('size');
    }
    final text = utf8.decode(bytes);
    final rows = _parse(text.startsWith('\uFEFF') ? text.substring(1) : text);
    if (rows.length < 2) throw const FormatException('empty');
    final index = rows.first.$2
        .map(_header)
        .toList()
        .indexWhere(
          (name) => name == 'business date' || name == 'tarikh perniagaan',
        );
    if (index < 0) throw const FormatException('headers');
    return historicalPeriodForDates(
      source,
      rows.skip(1).map((row) {
        if (row.$2.length != rows.first.$2.length) {
          throw const FormatException('columns');
        }
        return row.$2[index].trim();
      }),
    );
  }

  static DatasetPreview readHistoricalSales(
    Uint8List bytes, {
    required HistoricalImportPeriod period,
    required Iterable<({String id, String name})> menus,
    DateTime? now,
  }) {
    final checkedAt = now ?? DateTime.now();
    validateHistoricalPeriod(period, now: checkedAt);
    final today = malaysiaBusinessDate(checkedAt);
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
        if (!_validHistoricalDate(day, today) ||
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

  /// Normalize the workbook through the existing field and quantity validators.
  /// An ID outside the workbook must be an explicit canonical workspace ID.
  static DatasetPreview readWorkbook(
    DatasetWorkbook workbook, {
    required String namespace,
    required HistoricalImportPeriod? period,
    required List<InventoryItem> inventory,
    required Iterable<({String id, String name})> menus,
    DateTime? now,
  }) {
    if (workbook.exportScope != null) {
      throw const FormatException('xlsx-export');
    }
    String requiredValue(Map<String, String> row, String key) {
      final value = row[key];
      if (value == null || value.isEmpty) throw const FormatException('xlsx');
      return value;
    }

    String sourceId(Map<String, String> row, String key) {
      final id = requiredValue(row, key);
      if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:-]{0,99}$').hasMatch(id)) {
        throw const FormatException('xlsx');
      }
      return id;
    }

    Uint8List csv(List<List<String>> rows) => Uint8List.fromList(
      utf8.encode(
        rows
            .map(
              (row) => row.map((v) => '"${v.replaceAll('"', '""')}"').join(','),
            )
            .join('\n'),
      ),
    );

    final sheets = workbook.sheets;
    final ingredients = sheets['Ingredients'] ?? const <Map<String, String>>[];
    final menuRows = sheets['Menus'] ?? const <Map<String, String>>[];
    final sales = sheets['Sales History'] ?? const <Map<String, String>>[];
    if (!isImportSourceIdentifier(namespace)) {
      throw const FormatException('dataset-source');
    }
    if ((period != null) != sales.isNotEmpty) {
      throw const FormatException('historical-period');
    }
    final ingredientIds = <String, String>{};
    final menuIds = <String, String>{};
    final externalIds = <int, String>{};
    final byInventoryId = {
      for (final item in inventory)
        if (!item.isArchived) item.id: item,
    };
    final byMenuId = {for (final menu in menus) menu.id: menu.name};
    final canonical = <String, InventoryItem>{};
    final recipes = <String, List<String>>{};
    for (final (index, row) in ingredients.indexed) {
      final id = sourceId(row, 'ingredient source id');
      if (ingredientIds.containsKey(id)) throw const FormatException('xlsx');
      ingredientIds[id] = requiredValue(row, 'ingredient');
      externalIds[index + 2] = id;
    }
    for (final (index, row) in menuRows.indexed) {
      final id = sourceId(row, 'menu source id');
      if (menuIds.containsKey(id)) throw const FormatException('xlsx');
      menuIds[id] = requiredValue(row, 'menu name');
      externalIds[ingredients.length + index + 2] = id;
    }
    for (final link
        in sheets['Menu Ingredients'] ?? const <Map<String, String>>[]) {
      final menuId = sourceId(link, 'menu source id');
      if (!menuIds.containsKey(menuId)) throw const FormatException('xlsx');
      final id = requiredValue(link, 'ingredient source id');
      var name = ingredientIds[id];
      if (name == null) {
        final item = byInventoryId[id];
        if (item == null) throw const FormatException('xlsx');
        canonical[id] = item;
        name = item.name;
      }
      if (name.contains(':') || name.contains(';')) {
        throw const FormatException('xlsx');
      }
      final quantity = requiredValue(link, 'quantity per serving');
      final unit = requiredValue(link, 'unit');
      if (!RegExp(r'^\d+(?:\.\d+)?$').hasMatch(quantity) ||
          !const {'kg', 'g', 'L', 'ml', 'pcs'}.contains(unit)) {
        throw const FormatException('xlsx');
      }
      (recipes[menuId] ??= []).add('$name:$quantity:$unit');
    }
    if (recipes.length != menuIds.length) throw const FormatException('xlsx');
    if (canonical.values.any(
      (item) =>
          ingredientIds.values.any((name) => _key(name) == _key(item.name)),
    )) {
      throw const FormatException('xlsx');
    }
    const headers = [
      'ingredient',
      'menu name',
      'category',
      'quantity',
      'unit',
      'expiry date',
      'ingredients',
      'servings',
      'price',
      'price basis',
      'purchase cost',
      'purchase quantity',
      'purchase unit',
    ];
    final catalog = externalIds.isEmpty
        ? null
        : read(
            csv([
              headers,
              for (final row in ingredients)
                [
                  for (final key in [
                    'ingredient',
                    'ingredient category',
                    'quantity',
                    'unit',
                    'expiry date',
                  ])
                    if (key == 'ingredient category') ...[
                      '',
                      requiredValue(row, key),
                    ] else
                      requiredValue(row, key),
                  '',
                  '',
                  '',
                  '',
                  for (final key in [
                    'purchase cost',
                    'purchase quantity',
                    'purchase unit',
                  ])
                    row[key] ?? '',
                ],
              for (final row in menuRows)
                [
                  '',
                  requiredValue(row, 'menu name'),
                  requiredValue(row, 'menu category'),
                  '',
                  '',
                  '',
                  recipes[requiredValue(row, 'menu source id')]!.join(';'),
                  requiredValue(row, 'serving yield'),
                  requiredValue(row, 'selling price'),
                  requiredValue(row, 'price basis'),
                  '',
                  '',
                  '',
                ],
            ]),
            inventory: canonical.values.toList(),
            menus: const [],
          );
    final base = catalog?.registrationPlan().withSourceIdentity(
      namespace,
      externalIds,
    );
    if (base != null &&
        base.newIngredients.length + base.newMenus.length !=
            externalIds.length) {
      throw const FormatException('xlsx');
    }
    final normalizedSales = <({int row, BusinessJson payload})>[];
    final salePreview = <ImportPreviewRow>[];
    if (period != null) {
      // The historical parser checks dates, quantities and exact finance. A
      // separate temporary key selects the type of reference without aliasing it.
      final references = <String, ({String id, bool prospective})>{};
      final projected = <List<String>>[];
      for (final row in sales) {
        final id = requiredValue(row, 'menu source id');
        final prospective = menuIds.containsKey(id);
        if (!prospective && !byMenuId.containsKey(id)) {
          throw const FormatException('xlsx');
        }
        final key = 'ref-${projected.length}';
        references[key] = (id: id, prospective: prospective);
        projected.add([
          sourceId(row, 'source transaction id'),
          requiredValue(row, 'business date'),
          key,
          requiredValue(row, 'quantity'),
          requiredValue(row, 'unit price'),
          row['revenue'] ?? '',
        ]);
      }
      final history = readHistoricalSales(
        csv([
          [
            'source transaction id',
            'business date',
            'menu id',
            'quantity',
            'unit price',
            'revenue',
          ],
          ...projected,
        ]),
        period: period,
        menus: references.keys.map((key) => (id: key, name: key)),
        now: now,
      );
      final shift = externalIds.length;
      for (final sale in history.registrationPlan().historicalSales) {
        final payload = Map<String, Object?>.of(sale.payload);
        final target = references[payload.remove('menuId')]!;
        payload[target.prospective ? 'menuSourceId' : 'menuId'] = target.id;
        normalizedSales.add((
          row: sale.row + shift,
          payload: Map.unmodifiable(payload),
        ));
      }
      for (final row in history.rows) {
        final id = references[row.values[ImportField.menuId]]!.id;
        salePreview.add(
          ImportPreviewRow(
            row.number + shift,
            row.kind,
            Map.unmodifiable({...row.values, ImportField.menuId: id}),
            row.issues,
            row.existing,
          ),
        );
      }
      if (catalog == null) {
        return DatasetPreview._(
          history.headers,
          history.mapping,
          salePreview,
          DatasetRegistrationPlan._(
            existingIngredients: const {},
            newIngredients: const [],
            newMenus: const [],
            historicalSales: normalizedSales,
            period: period,
          ),
          const {},
        );
      }
    }
    return DatasetPreview._(
      catalog!.headers,
      catalog.mapping,
      [...catalog.rows, ...salePreview],
      DatasetRegistrationPlan._(
        existingIngredients: base!.existingIngredients,
        newIngredients: base.newIngredients,
        newMenus: base.newMenus,
        sourceIdentity: base.sourceIdentity,
        historicalSales: normalizedSales,
        period: period,
      ),
      const {},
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
    this.sourceIdentity,
  }) : existingIngredients = Map.unmodifiable(existingIngredients),
       newIngredients = List.unmodifiable(newIngredients),
       newMenus = List.unmodifiable(newMenus),
       historicalSales = List.unmodifiable(historicalSales);

  final Map<String, DatasetExistingIngredient> existingIngredients;
  final List<DatasetIngredientRegistration> newIngredients;
  final List<DatasetMenuRegistration> newMenus;
  final List<({int row, BusinessJson payload})> historicalSales;
  final HistoricalImportPeriod? period;
  final BusinessJson? sourceIdentity;

  DatasetRegistrationPlan withSourceIdentity(
    String namespace,
    Map<int, String> externalIds,
  ) {
    final rows = {
      for (final row in newIngredients)
        row.rowNumber: 'ingredient:${row._configuration.name}',
      for (final row in newMenus)
        row.rowNumber: 'menu:${row._configuration['menuName']}',
    };
    if (period != null ||
        rows.isEmpty ||
        rows.length != externalIds.length ||
        !RegExp(r'^[a-z0-9][a-z0-9._-]{0,63}$').hasMatch(namespace) ||
        rows.keys.any(
          (row) => !RegExp(
            r'^[A-Za-z0-9][A-Za-z0-9._:-]{0,99}$',
          ).hasMatch(externalIds[row] ?? ''),
        )) {
      throw const FormatException('Invalid dataset source identity.');
    }
    return DatasetRegistrationPlan._(
      existingIngredients: existingIngredients,
      newIngredients: newIngredients,
      newMenus: newMenus,
      sourceIdentity: Map.unmodifiable({
        'namespace': namespace,
        'rows': List.unmodifiable([
          for (final row in rows.entries)
            Map.unmodifiable({
              'row': row.value,
              'externalId': externalIds[row.key]!,
            }),
        ]),
      }),
    );
  }

  DatasetRegistrationPlan withCatalogIngredientPhotos(
    String? Function(String)? matchIngredient,
  ) {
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
      newMenus: newMenus,
      historicalSales: historicalSales,
      period: period,
      sourceIdentity: sourceIdentity,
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

  /// The bounded workbook preview. KEEP is implicit for records outside the plan.
  Map<int, String> get admissionDecisions => Map.unmodifiable({
    if (_snapshot.admission case final admission?)
      for (final row in _snapshot.rows)
        row.number: admission.rows[row.key]!.decision,
  });
}

typedef _DatasetImportRow = ({String key, int number, String kind});
typedef _DatasetImportReceipt = ({
  String datasetId,
  String operationKey,
  String kind,
  String status,
  String? createdId,
});

final _importDigest = RegExp(r'^[a-f0-9]{64}$');

class _MixedAdmission {
  const _MixedAdmission(this.id, this.rows);
  final String id;
  final Map<String, ({String decision, String operationKey})> rows;

  factory _MixedAdmission.decode(
    BusinessJson response,
    List<_DatasetImportRow> expected, {
    bool compact = false,
  }) {
    final id = response['datasetId'];
    final rows = response['rows'];
    if (response.length != 3 ||
        response['schemaVersion'] != 1 ||
        id is! String ||
        _importDigest.stringMatch(id) != id ||
        rows is! List ||
        rows.length != expected.length) {
      throw const FormatException('Invalid mixed dataset admission.');
    }
    final expectedKeys = expected.map((row) => row.key).toSet();
    final result = <String, ({String decision, String operationKey})>{};
    final keys = <String>{};
    for (final value in rows) {
      final Object? name, decision, key;
      if (compact) {
        if (value is! List || value.length != 3) {
          throw const FormatException('Invalid compact dataset admission row.');
        }
        name = value[0];
        decision = const {'a': 'add', 's': 'skip', 'r': 'review'}[value[1]];
        key = value[2];
      } else {
        final row = businessObject(value);
        if (row.length != 3) {
          throw const FormatException('Invalid dataset admission row.');
        }
        name = row['row'];
        decision = row['decision'];
        key = row['operationKey'];
      }
      if (name is! String ||
          !expectedKeys.remove(name) ||
          decision is! String ||
          !const {'add', 'skip', 'review'}.contains(decision) ||
          key is! String ||
          _importDigest.stringMatch(key) != key ||
          !keys.add(key)) {
        throw const FormatException('Invalid mixed dataset row admission.');
      }
      result[name] = (decision: decision, operationKey: key);
    }
    return _MixedAdmission(id, Map.unmodifiable(result));
  }

  BusinessJson encode(List<_DatasetImportRow> ordered) => {
    'schemaVersion': 1,
    'datasetId': id,
    'rows': [
      for (final row in ordered)
        {
          'row': row.key,
          'decision': rows[row.key]!.decision,
          'operationKey': rows[row.key]!.operationKey,
        },
    ],
  };
}

// Version 1 wire values are positional and lossless. The parent journal keeps
// the original manifest and pins the encoder through its own version field.
BusinessJson _compactDatasetManifest(BusinessJson manifest) {
  void fields(
    BusinessJson row,
    Set<String> required, [
    Set<String> optional = const {},
  ]) {
    if (!required.every(row.containsKey) ||
        row.keys.any(
          (key) => !required.contains(key) && !optional.contains(key),
        )) {
      throw const FormatException('Unexpected mixed dataset field.');
    }
  }

  fields(manifest, const {'catalog', 'period', 'historicalSales'});
  final catalog = businessObject(manifest['catalog']);
  fields(catalog, const {'ingredients', 'menus', 'sourceIdentity'});
  final identity = businessObject(catalog['sourceIdentity']);
  fields(identity, const {'namespace', 'rows'});
  final ids = <String, Object?>{};
  for (final raw in identity['rows'] as List) {
    final row = businessObject(raw);
    fields(row, const {'row', 'externalId'});
    final name = row['row'] as String;
    if (ids.containsKey(name)) {
      throw const FormatException('Duplicate source row.');
    }
    ids[name] = row['externalId'];
  }
  final ingredients = <List<Object?>>[];
  for (final raw in catalog['ingredients'] as List) {
    final row = businessObject(raw);
    fields(
      row,
      const {'name', 'category', 'quantity', 'unit', 'expiryDate'},
      const {'purchaseCost', 'imageUrl'},
    );
    ingredients.add([
      row['name'],
      row['category'],
      row['quantity'],
      row['unit'],
      row['expiryDate'],
      ids.remove('ingredient:${row['name']}'),
      row['purchaseCost'],
      row['imageUrl'],
    ]);
  }
  final menus = <List<Object?>>[];
  var linkCount = 0;
  for (final raw in catalog['menus'] as List) {
    final row = businessObject(raw);
    fields(
      row,
      const {
        'menuName',
        'servingYield',
        'sellingPriceSen',
        'sellingPriceBasis',
        'categoryId',
        'ingredientRequirements',
      },
      const {'photoId'},
    );
    final links = <List<Object?>>[];
    for (final rawLink in row['ingredientRequirements'] as List) {
      final link = businessObject(rawLink);
      fields(
        link,
        link.containsKey('itemId')
            ? const {'itemId', 'itemName', 'itemUnit', 'quantity', 'unit'}
            : const {'ingredientName', 'quantity', 'unit'},
      );
      links.add(
        link.containsKey('itemId')
            ? [
                1,
                link['itemId'],
                link['itemName'],
                link['itemUnit'],
                link['quantity'],
                link['unit'],
              ]
            : [0, link['ingredientName'], link['quantity'], link['unit']],
      );
    }
    linkCount += links.length;
    menus.add([
      row['menuName'],
      row['servingYield'],
      row['sellingPriceSen'],
      row['sellingPriceBasis'],
      row['categoryId'],
      links,
      ids.remove('menu:${row['menuName']}'),
      row['photoId'],
    ]);
  }
  if (ids.isNotEmpty || linkCount > 228) {
    throw const FormatException('Mixed dataset source or relationship limit.');
  }
  final rawPeriod = manifest['period'];
  final period = rawPeriod == null ? null : businessObject(rawPeriod);
  if (period != null) fields(period, const {'source', 'start', 'end'});
  final sales = <List<Object?>>[];
  for (final raw in manifest['historicalSales'] as List) {
    final row = businessObject(raw);
    final sourceMenu = row['menuSourceId'];
    final canonicalMenu = row['menuId'];
    if ((sourceMenu is String) == (canonicalMenu is String) ||
        row.length != 5 ||
        !row.keys.every(
          const {
            'sourceId',
            'businessDate',
            'menuSourceId',
            'menuId',
            'quantity',
            'unitPriceSen',
          }.contains,
        )) {
      throw const FormatException('Invalid historical sale reference.');
    }
    sales.add([
      row['sourceId'],
      row['businessDate'],
      sourceMenu,
      canonicalMenu,
      row['quantity'],
      row['unitPriceSen'],
    ]);
  }
  return {
    'v': 1,
    'n': identity['namespace'],
    'i': ingredients,
    'm': menus,
    'p': period == null
        ? null
        : [period['source'], period['start'], period['end']],
    's': sales,
  };
}

class _DatasetImportSnapshot {
  _DatasetImportSnapshot(
    this.manifest,
    this.rows, {
    this.admission,
    this.compact = false,
  });
  final BusinessJson manifest;
  final List<_DatasetImportRow> rows;
  final _MixedAdmission? admission;
  final bool compact;
  late final BusinessJson wireManifest = compact
      ? _compactDatasetManifest(manifest)
      : manifest;
  bool get isMixed => manifest.containsKey('catalog');
  static const maxMixedRows = 100;

  factory _DatasetImportSnapshot.mixed(
    DatasetRegistrationPlan catalog,
    HistoricalImportPeriod? period,
    List<({int row, BusinessJson payload})> historicalSales,
  ) {
    final hasCatalog =
        catalog.newIngredients.isNotEmpty || catalog.newMenus.isNotEmpty;
    if ((!hasCatalog && historicalSales.isEmpty) ||
        (hasCatalog && catalog.sourceIdentity == null) ||
        ((period != null) != historicalSales.isNotEmpty)) {
      throw const FormatException('Expected a source-aware mixed dataset.');
    }
    final registration = hasCatalog
        ? _DatasetImportSnapshot.fromPlan(
            DatasetRegistrationPlan._(
              existingIngredients: catalog.existingIngredients,
              newIngredients: catalog.newIngredients,
              newMenus: catalog.newMenus,
              sourceIdentity: catalog.sourceIdentity,
            ),
          )
        : _DatasetImportSnapshot({
            'ingredients': [],
            'menus': [],
            'sourceIdentity': {'namespace': '', 'rows': []},
          }, const []);
    final rows = [
      ...registration.rows,
      for (final sale in historicalSales)
        (
          key: 'sale:${sale.payload['sourceId']}',
          number: sale.row,
          kind: 'sale',
        ),
    ];
    _validateMixedRows(rows, compact: true);
    // Detach from the caller before requesting admission or showing confirmation.
    final manifest = businessObject(
      jsonDecode(
        jsonEncode({
          'catalog': registration.manifest,
          'period': period == null
              ? null
              : {
                  'source': period.source,
                  'start': period.start,
                  'end': period.end,
                },
          'historicalSales': [for (final sale in historicalSales) sale.payload],
        }),
      ),
    );
    return _DatasetImportSnapshot(
      manifest,
      List.unmodifiable(rows),
      compact: true,
    );
  }

  static void _validateMixedRows(
    List<_DatasetImportRow> rows, {
    required bool compact,
  }) {
    const order = {'ingredient': 0, 'menu': 1, 'sale': 2};
    var last = 0;
    final keys = <String>{};
    final numbers = <int>{};
    if (rows.length < (compact ? 1 : 2) ||
        rows.length > (compact ? 565 : maxMixedRows) ||
        (compact &&
            (rows.where((row) => row.kind != 'sale').length > 120 ||
                rows.where((row) => row.kind == 'sale').length > 445))) {
      throw const FormatException('Mixed dataset row limit.');
    }
    for (final row in rows) {
      final rank = order[row.kind];
      if (rank == null ||
          rank < last ||
          !row.key.startsWith('${row.kind}:') ||
          row.number < 1 ||
          !keys.add(row.key) ||
          !numbers.add(row.number)) {
        throw const FormatException('Mixed dataset row order or identity.');
      }
      last = rank;
    }
    if (!compact && (rows.first.kind == 'sale' || last != order['sale'])) {
      throw const FormatException('Expected both catalog and historical rows.');
    }
  }

  factory _DatasetImportSnapshot.fromPlan(DatasetRegistrationPlan plan) {
    if (plan.period case final period?) {
      if (plan.newIngredients.isNotEmpty ||
          plan.newMenus.isNotEmpty ||
          plan.sourceIdentity != null) {
        throw const FormatException('Mixed dataset admission is unavailable.');
      }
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
      'sourceIdentity': ?plan.sourceIdentity,
    }, rows);
  }

  String encode() => jsonEncode({
    if (admission != null) 'version': compact ? 2 : 1,
    'manifest': manifest,
    if (admission case final value?) 'admission': value.encode(rows),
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
    if (rows.isEmpty ||
        rows.length > (stored['version'] == 2 ? 565 : DatasetPreview.maxRows)) {
      throw const FormatException('Import rows.');
    }
    final manifest = businessObject(stored['manifest']);
    if (!manifest.containsKey('catalog')) {
      if (stored.length != 2) throw const FormatException('Import snapshot.');
      return _DatasetImportSnapshot(manifest, rows);
    }
    if (stored.length != 4 || !const {1, 2}.contains(stored['version'])) {
      throw const FormatException(
        'Unsupported mixed dataset recovery version.',
      );
    }
    final compact = stored['version'] == 2;
    _validateMixedRows(rows, compact: compact);
    final admission = _MixedAdmission.decode(
      businessObject(stored['admission']),
      rows,
    );
    return _DatasetImportSnapshot(
      manifest,
      rows,
      admission: admission,
      compact: compact,
    );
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
    this.sourceDigest,
  });

  final BusinessInsightsService service;
  final TransactionalJournalEngine journal;
  final String projectId;
  final FutureOr<String> Function(String)? sourceDigest;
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

  Future<DatasetImportResult?> startRecovery(
    String datasetId, {
    bool resumeUndispatched = false,
  }) => _start(
    (progress) => recover(
      datasetId,
      resumeUndispatched: resumeUndispatched,
      onProgress: progress,
    ),
    registration: resumeUndispatched,
  );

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

  Future<String> portableSource(Uint8List bytes) async {
    final revision = _workspace.authorityRevision;
    _check(revision);
    final hash = sourceDigest;
    if (hash == null) throw const FormatException('dataset-source');
    Future<String> digest(String input) async {
      final result = await hash(input);
      _check(revision);
      if (_importDigest.stringMatch(result) != result) {
        throw const FormatException('dataset-source');
      }
      return result;
    }

    // The existing Android digest channel accepts at most 16 KiB of text.
    const blockSize = 12000;
    final blocks = StringBuffer('velora-portable-dataset-v1:');
    for (var start = 0; start < bytes.length; start += blockSize) {
      final end = (start + blockSize).clamp(0, bytes.length);
      blocks.write(
        await digest(base64Encode(Uint8List.sublistView(bytes, start, end))),
      );
    }
    return digest(blocks.toString());
  }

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

  Future<ConfirmableDatasetImport> preflightMixed(
    DatasetRegistrationPlan catalog, {
    required HistoricalImportPeriod? period,
    required List<({int row, BusinessJson payload})> historicalSales,
  }) async {
    final revision = _workspace.authorityRevision;
    _check(revision);
    final snapshot = _DatasetImportSnapshot.mixed(
      catalog,
      period,
      historicalSales,
    );
    _requireRequestSize(snapshot);
    final admission = await _preflight(snapshot, revision);
    return ConfirmableDatasetImport._(
      this,
      revision,
      _DatasetImportSnapshot(
        snapshot.manifest,
        snapshot.rows,
        admission: admission,
        compact: snapshot.compact,
      ),
    );
  }

  Future<_MixedAdmission> _preflight(
    _DatasetImportSnapshot snapshot,
    int revision,
  ) async {
    final response = await service.transport.post('/dataset-import/preflight', {
      ..._workspace.mutationData,
      'manifest': snapshot.wireManifest,
    }, requireEpisode: () => _check(revision));
    _check(revision);
    return _MixedAdmission.decode(
      response,
      snapshot.rows,
      compact: snapshot.compact,
    );
  }

  /// Plans existing historical requests without dispatching or reserving dates.
  /// The caller must use canonical menu IDs and separately qualify admission.
  List<DatasetRegistrationPlan> planHistoricalBatches(
    DatasetRegistrationPlan plan,
  ) {
    _check(_workspace.authorityRevision);
    if (plan.period == null ||
        plan.historicalSales.isEmpty ||
        plan.newIngredients.isNotEmpty ||
        plan.newMenus.isNotEmpty ||
        plan.sourceIdentity != null) {
      throw const FormatException('Expected a historical-only dataset plan.');
    }
    final sourceIds = <Object?>{};
    for (final row in plan.historicalSales) {
      final sourceId = row.payload['sourceId'];
      if (sourceId is! String || !sourceIds.add(sourceId)) {
        throw const FormatException('Duplicate or invalid source transaction.');
      }
    }

    final batches = <DatasetRegistrationPlan>[];
    for (var start = 0; start < plan.historicalSales.length;) {
      var low = start + 1;
      var high = (start + DatasetPreview.maxRows).clamp(
        low,
        plan.historicalSales.length,
      );
      DatasetRegistrationPlan? largest;
      var end = start;
      while (low <= high) {
        final candidateEnd = (low + high) ~/ 2;
        final candidate = DatasetRegistrationPlan._(
          existingIngredients: const {},
          newIngredients: const [],
          newMenus: const [],
          historicalSales: plan.historicalSales.sublist(start, candidateEnd),
          period: plan.period,
        );
        try {
          bind(candidate);
          largest = candidate;
          end = candidateEnd;
          low = candidateEnd + 1;
        } on BusinessInsightsFailure catch (failure) {
          if (failure.code != 'too-large') rethrow;
          high = candidateEnd - 1;
        }
      }
      if (largest == null) {
        throw const BusinessInsightsFailure('too-large');
      }
      batches.add(largest);
      start = end;
    }
    return List.unmodifiable(batches);
  }

  void _requireRequestSize(_DatasetImportSnapshot snapshot) {
    final identifier = List.filled(64, '0').join();
    final widest = snapshot.rows.reduce(
      (a, b) =>
          utf8.encode(jsonEncode(a.key)).length >=
              utf8.encode(jsonEncode(b.key)).length
          ? a
          : b,
    );
    final body = {
      ..._request(snapshot, widest),
      'datasetId': identifier,
      'operationKey': identifier,
    };
    if (utf8.encode(jsonEncode(body)).length >
        BusinessInsightsTransport.datasetRequestMaxBytes) {
      throw const BusinessInsightsFailure('too-large');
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
      final admission = snapshot.admission;
      final String id;
      if (admission == null) {
        id = (await _observe(
          snapshot,
          snapshot.rows.first,
          revision,
        )).datasetId;
      } else {
        if (admission.rows.values.any((row) => row.decision == 'review')) {
          throw const BusinessInsightsFailure('dataset-review-required');
        }
        final current = await _preflight(snapshot, revision);
        if (jsonEncode(current.encode(snapshot.rows)) !=
            jsonEncode(admission.encode(snapshot.rows))) {
          throw const BusinessInsightsFailure('stale-import');
        }
        id = admission.id;
      }
      final confirmed = await _persistSnapshot(
        _address(id),
        snapshot,
        revision,
      );
      return await _run(
        confirmed,
        id,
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
    bool resumeUndispatched = false,
    void Function(DatasetImportResult)? onProgress,
  }) async {
    if (_busy) throw const BusinessInsightsFailure('busy');
    _busy = true;
    try {
      final revision = _workspace.authorityRevision;
      _check(revision);
      final root = _address(datasetId);
      final encoded = await journal.transaction(
        (tx) => _readSnapshot(tx, root),
      );
      final snapshot = _DatasetImportSnapshot.decode(encoded);
      _check(revision);
      final admission = snapshot.admission;
      if (admission != null && admission.id != datasetId) {
        throw const BusinessInsightsFailure('stale-import');
      }
      if (resumeUndispatched) {
        if (admission == null) {
          throw const BusinessInsightsFailure('permission-denied');
        }
        final current = await _preflight(snapshot, revision);
        if (current.id != admission.id ||
            snapshot.rows.any(
              (row) =>
                  current.rows[row.key]!.operationKey !=
                  admission.rows[row.key]!.operationKey,
            )) {
          throw const BusinessInsightsFailure('stale-import');
        }
        if (current.rows.values.any((row) => row.decision == 'review')) {
          throw const BusinessInsightsFailure('dataset-review-required');
        }
      }
      return await _run(
        snapshot,
        datasetId,
        revision,
        execute: resumeUndispatched,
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

  Future<String> _readSnapshot(
    JournalStorageTransaction tx,
    String root,
  ) async {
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
    return encoded.toString();
  }

  Future<_DatasetImportSnapshot> _persistSnapshot(
    String root,
    _DatasetImportSnapshot snapshot,
    int revision,
  ) async {
    // Split at rune boundaries under the SQLite per-record bound.
    final encoded = snapshot.encode();
    final parts = <String>[];
    var part = StringBuffer();
    var count = 0;
    for (final rune in encoded.runes) {
      part.writeCharCode(rune);
      if (++count == 3500) {
        parts.add(part.toString());
        part = StringBuffer();
        count = 0;
      }
    }
    if (count != 0) parts.add(part.toString());
    if (parts.length > 100) throw const BusinessInsightsFailure('too-large');
    final confirmed = await journal.transaction((tx) async {
      if (await tx.read('$root/snapshot') != null) {
        if (!snapshot.isMixed) return snapshot;
        final previous = _DatasetImportSnapshot.decode(
          await _readSnapshot(tx, root),
        );
        final original = previous.admission;
        final current = snapshot.admission!;
        // A new preview may see our earlier commits. Restore the exact
        // confirmed requests and approve only the ADD-to-SKIP transition.
        if (original == null ||
            original.id != current.id ||
            original.rows.length != current.rows.length ||
            snapshot.rows.any((row) {
              final old = original.rows[row.key];
              final next = current.rows[row.key]!;
              return old == null ||
                  old.operationKey != next.operationKey ||
                  (old.decision != next.decision &&
                      !(old.decision == 'add' && next.decision == 'skip'));
            }) ||
            _DatasetImportSnapshot(
                  snapshot.manifest,
                  snapshot.rows,
                  admission: original,
                  compact: snapshot.compact,
                ).encode() !=
                previous.encode()) {
          throw const BusinessInsightsFailure('stale-import');
        }
        return previous;
      }
      for (var index = 0; index < parts.length; index++) {
        await tx.put('$root/snapshot/$index', parts[index]);
      }
      await tx.put('$root/snapshot', parts.length.toString());
      _check(revision);
      return snapshot;
    });
    _check(revision);
    return confirmed;
  }

  BusinessJson _request(
    _DatasetImportSnapshot snapshot,
    _DatasetImportRow row,
  ) => {
    ..._workspace.mutationData,
    'manifest': snapshot.wireManifest,
    'row': row.key,
    if (snapshot.admission case final admission?) ...{
      'datasetId': admission.id,
      'operationKey': admission.rows[row.key]!.operationKey,
    },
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
      kind: row.kind,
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
    final committedRows = <String>{};
    final catalog = snapshot.isMixed
        ? businessObject(snapshot.manifest['catalog'])
        : snapshot.manifest;
    final saleDependencies = <String, String>{};
    if (snapshot.isMixed) {
      final menuSources = {
        for (final raw
            in businessObject(catalog['sourceIdentity'])['rows'] as List)
          if ((businessObject(raw)['row'] as String).startsWith('menu:'))
            businessObject(raw)['externalId']:
                businessObject(raw)['row'] as String,
      };
      for (final raw in snapshot.manifest['historicalSales'] as List) {
        final sale = businessObject(raw);
        if (sale.containsKey('menuSourceId')) {
          final dependency = menuSources[sale['menuSourceId']];
          if (dependency == null) {
            throw const FormatException('Mixed sale reference.');
          }
          saleDependencies['sale:${sale['sourceId']}'] = dependency;
        }
      }
    }
    final menus = {
      for (final raw in (catalog['menus'] as List<Object?>? ?? const []))
        'menu:${businessObject(raw)['menuName']}': businessObject(raw),
    };
    for (final row in snapshot.rows) {
      _check(revision);
      if (execute && _stopDispatch) break;
      _DatasetImportReceipt observed;
      try {
        observed = await _observe(snapshot, row, revision);
      } on BusinessInsightsFailure catch (failure) {
        _check(revision);
        if (!execute ||
            _stopDispatch ||
            !const {
              'request-timeout',
              'network-failure',
            }.contains(failure.code)) {
          rethrow;
        }
        observed = await _observe(snapshot, row, revision);
      }
      if (observed.datasetId != datasetId ||
          (snapshot.admission != null &&
              observed.operationKey !=
                  snapshot.admission!.rows[row.key]!.operationKey)) {
        throw const BusinessInsightsFailure('stale-import');
      }
      final key = observed.operationKey;
      final address = snapshot.isMixed
          ? '$root/child/$key'
          : '$root/row/${key.substring(0, 2)}';
      if (observed.status == 'committed') {
        final outcome = (
          state: DatasetRowState.committed,
          createdId: observed.createdId,
        );
        await _saveOutcome(
          address,
          key,
          outcome,
          revision,
          receipt: snapshot.isMixed ? observed : null,
        );
        observedRows.add(row.number);
        publish(row.number, outcome);
        committedRows.add(row.key);
        continue;
      }

      final menu = menus[row.key];
      if (menu != null) {
        final requirements = menu['ingredientRequirements'] as List<Object?>;
        if (requirements.any((raw) {
          final ingredient = businessObject(raw)['ingredientName'];
          return ingredient != null &&
              !committedRows.contains('ingredient:$ingredient');
        })) {
          publish(row.number, (
            state: DatasetRowState.blockedDependency,
            createdId: null,
          ));
          continue;
        }
      }

      final dependency = saleDependencies[row.key];
      if (dependency != null && !committedRows.contains(dependency)) {
        publish(row.number, (
          state: DatasetRowState.blockedDependency,
          createdId: null,
        ));
        continue;
      }

      final prior = await journal.transaction(
        (tx) async => (await _rowBucket(tx, address))[key],
      );
      _check(revision);
      final saved = prior == null ? null : businessObject(prior);
      final name = saved?['state'];
      if ((prior != null &&
              (snapshot.isMixed || name != 'blockedDependency')) ||
          !execute) {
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
        if (snapshot.isMixed &&
            execute &&
            (saved?['conflict'] == true ||
                const {
                  'dispatched',
                  'outcomeUnknown',
                  'committed',
                }.contains(name))) {
          break;
        }
        continue;
      }
      // CAS commit precedes dispatch. Another local coordinator that loses
      // the CAS cannot dispatch; on restart this marker only permits reads.
      final claimed = await journal.transaction((tx) async {
        final bucket = await _rowBucket(tx, address);
        if (_stopDispatch) return false;
        final previous = bucket[key];
        if (previous != null &&
            (snapshot.isMixed ||
                businessObject(previous)['state'] != 'blockedDependency')) {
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
        if (snapshot.isMixed) break;
        continue;
      }
      DatasetRowOutcome outcome;
      _DatasetImportReceipt? committedReceipt;
      var conflict = false;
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
        if (snapshot.isMixed && receipt.status == 'committed') {
          committedReceipt = receipt;
        }
        outcome = (
          state: receipt.status == 'committed'
              ? DatasetRowState.committed
              : DatasetRowState.blockedDependency,
          createdId: receipt.createdId,
        );
      } on BusinessInsightsFailure catch (failure) {
        _check(revision);
        conflict =
            snapshot.isMixed &&
            !failure.outcomeUnknown &&
            const {
              'permission-denied',
              'failed-precondition',
              'historical-period-conflict',
              'historical-transaction-conflict',
              'dataset-review-required',
              'dataset-identity-conflict',
            }.contains(failure.code);
        outcome = (
          state:
              !failure.outcomeUnknown &&
                  const {
                    'invalid-argument',
                    'permission-denied',
                    'failed-precondition',
                    'historical-period-conflict',
                    'historical-transaction-conflict',
                    'dataset-review-required',
                    'dataset-identity-conflict',
                  }.contains(failure.code)
              ? DatasetRowState.definitivelyRejected
              : DatasetRowState.outcomeUnknown,
          createdId: null,
        );
      } on FormatException {
        _check(revision);
        outcome = (state: DatasetRowState.outcomeUnknown, createdId: null);
      }
      await _saveOutcome(
        address,
        key,
        outcome,
        revision,
        receipt: committedReceipt,
        conflict: conflict,
      );
      if (snapshot.isMixed &&
          !conflict &&
          !_stopDispatch &&
          outcome.state == DatasetRowState.outcomeUnknown) {
        try {
          final recovered = await _observe(snapshot, row, revision);
          _check(revision);
          if (recovered.datasetId != datasetId ||
              recovered.operationKey != key) {
            throw const BusinessInsightsFailure('stale-import');
          }
          if (recovered.status == 'committed') {
            outcome = (
              state: DatasetRowState.committed,
              createdId: recovered.createdId,
            );
            await _saveOutcome(
              address,
              key,
              outcome,
              revision,
              receipt: recovered,
            );
            observedRows.add(row.number);
          }
        } on BusinessInsightsFailure catch (failure) {
          _check(revision);
          if (!const {
            'request-timeout',
            'network-failure',
          }.contains(failure.code)) {
            rethrow;
          }
        }
      }
      publish(row.number, outcome);
      if (outcome.state == DatasetRowState.committed) {
        committedRows.add(row.key);
      }
      if (snapshot.isMixed &&
          (conflict || outcome.state == DatasetRowState.outcomeUnknown)) {
        break;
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
    int revision, {
    _DatasetImportReceipt? receipt,
    bool conflict = false,
  }) async {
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
        if (conflict) 'conflict': true,
        'createdId': ?outcome.createdId,
        if (receipt != null)
          'receipt': {
            'schemaVersion': 1,
            'datasetId': receipt.datasetId,
            'operationKey': receipt.operationKey,
            'kind': receipt.kind,
            'status': receipt.status,
            'createdId': receipt.createdId,
          },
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
