import 'dart:convert';
import 'dart:typed_data';

import '../models/inventory_item.dart';
import '../screens/inventory/add_item/widgets_add/add_item_text_field.dart'
    show InventoryCatalog, InventoryCatalogItem;
import '../services/business_insights_service.dart';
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

enum ImportKind { ingredient, menu }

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
  const DatasetPreview(this.headers, this.mapping, this.rows);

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
          }
        } on FormatException {
          menu.issues.add(ImportIssue.invalid);
        }
      }
    }

    return DatasetPreview(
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
    );
  }

  static List<(int, List<String>)> _parse(String input) {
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
