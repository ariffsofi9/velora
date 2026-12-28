import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:excel_plus/excel_plus.dart';
// These packages are pinned by the approved workbook dependency resolution.
// ignore: depend_on_referenced_packages
import 'package:archive/archive.dart'
    show Archive, ArchiveFile, ZipEncoder, getCrc32;
// ignore: depend_on_referenced_packages
import 'package:xml/xml.dart';
// ignore: depend_on_referenced_packages
import 'package:xml/xml_events.dart';

/// The supported XLSX package and sheet contract. No external parts are loaded.
class DatasetWorkbook {
  DatasetWorkbook._(this.sheets, this.exportScope);

  static const maxBytes = 1024 * 1024;
  static const _expandedLimit = 8 * maxBytes;
  static const _sheetNs =
      'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  static const _officeRel =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  static const _packageRel =
      'http://schemas.openxmlformats.org/package/2006/relationships';
  static const _contentNs =
      'http://schemas.openxmlformats.org/package/2006/content-types';
  static const _package = 'application/vnd.openxmlformats-';
  static const _spreadsheet = '${_package}officedocument.spreadsheetml.';
  static final _tablePart = RegExp(r'^xl/tables/table[1-9][0-9]{0,2}\.xml$');
  static final _tableRelations = RegExp(
    r'^xl/worksheets/_rels/sheet[1-9][0-9]{0,2}\.xml\.rels$',
  );
  static const _headers = <String, List<String>>{
    'Ingredients': [
      'ingredient source id',
      'ingredient',
      'ingredient category',
      'quantity',
      'unit',
      'expiry date',
      'purchase cost',
      'purchase quantity',
      'purchase unit',
    ],
    'Menus': [
      'menu source id',
      'menu name',
      'menu category',
      'serving yield',
      'selling price',
      'price basis',
    ],
    'Menu Ingredients': [
      'menu source id',
      'ingredient source id',
      'quantity per serving',
      'unit',
    ],
    'Sales History': [
      'source transaction id',
      'business date',
      'menu source id',
      'quantity',
      'unit price',
      'revenue',
    ],
  };
  static const _optional = {
    'purchase cost',
    'purchase quantity',
    'purchase unit',
    'revenue',
  };
  static const _sheetAliases = {
    'inventory': 'Ingredients',
    'menu': 'Menus',
    'recipe ingredients': 'Menu Ingredients',
  };
  static const _columnAliases = {
    'ingredient id': 'ingredient source id',
    'ingredient name': 'ingredient',
    'stock quantity': 'quantity',
    'menu id': 'menu source id',
    'servings': 'serving yield',
    'selling price myr': 'selling price',
  };

  static String _label(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'[\s_]+'), ' ');

  static String _sheetName(String value) =>
      _sheetAliases[_label(value)] ??
      _headers.keys.firstWhere(
        (name) => _label(name) == _label(value),
        orElse: () => value,
      );
  final Map<String, List<Map<String, String>>> sheets;
  final ({String cafeId, String start, String end})? exportScope;

  static const _versionPrefix = 'velora export v2:';
  static const _exportHeaders = {
    'Ingredients': [
      'canonical id',
      'ingredient',
      'ingredient category',
      'quantity',
      'unit',
      'expiry date',
      'lifecycle',
      'purchase cost sen',
      'purchase quantity',
      'purchase unit',
      'photo',
      'source namespace',
      'external id',
      'source fingerprint',
      'original values',
      'direct import',
    ],
    'Menus': [
      'canonical id',
      'menu name',
      'menu category',
      'serving yield',
      'selling price sen',
      'price basis',
      'lifecycle',
      'photo',
      'recipe',
      'source namespace',
      'external id',
      'source fingerprint',
      'original values',
      'direct import',
    ],
    'Menu Ingredients': [
      'menu canonical id',
      'ingredient canonical id',
      'quantity per serving',
      'unit',
    ],
    'Sales History': [
      'event id',
      'event type',
      'business date',
      'menu canonical id',
      'menu name',
      'quantity',
      'unit price sen',
      'revenue sen',
      'source namespace',
      'external id',
      'original event id',
      'correction reason',
      'range inclusion',
      'direct import',
    ],
  };
  static const _exportNumbers = {
    'quantity',
    'purchase cost sen',
    'serving yield',
    'selling price sen',
    'unit price sen',
    'revenue sen',
  };

  bool get hasSales => sheets['Sales History']?.isNotEmpty ?? false;

  ({int skip, int review, int keep, int reporting}) compareExport(
    DatasetWorkbook current,
  ) {
    if (exportScope == null || exportScope != current.exportScope) _invalid();
    var skip = 0, review = 0, keep = 0, reporting = 0;
    for (final entry in sheets.entries) {
      String key(Map<String, String> row) => switch (entry.key) {
        'Menu Ingredients' => jsonEncode([
          row['menu canonical id'],
          row['ingredient canonical id'],
        ]),
        'Sales History' => row['event id'] ?? _invalid(),
        _ => row['canonical id'] ?? _invalid(),
      };
      final actual = {
        for (final row in current.sheets[entry.key]!) key(row): row,
      };
      final seen = <String>{};
      for (final row in entry.value) {
        final id = key(row);
        if (!seen.add(id)) _invalid();
        final baseline = actual[id];
        if (baseline == null ||
            row.length != baseline.length ||
            row.entries.any((field) => baseline[field.key] != field.value)) {
          review++;
        } else if (baseline['direct import'] == 'reporting-only') {
          reporting++;
        } else {
          skip++;
        }
      }
      keep += actual.keys.where((id) => !seen.contains(id)).length;
    }
    return (skip: skip, review: review, keep: keep, reporting: reporting);
  }

  static Uint8List encodeExport(
    ({
      String cafeId,
      String start,
      String end,
      Map<String, List<Map<String, Object?>>> sheets,
    })
    input,
  ) {
    final scope = jsonEncode([input.cafeId, input.start, input.end]);
    final marker = _versionPrefix + base64Url.encode(utf8.encode(scope));
    final book = Excel.createExcel();
    book.rename('Sheet1', 'Ingredients');
    final expected = <String, List<Map<String, String>>>{};
    var textBytes = 0;
    for (final entry in _exportHeaders.entries) {
      final sheet = book[entry.key];
      sheet.appendRow([
        for (final column in entry.value) TextCellValue(column),
        TextCellValue(marker),
      ]);
      final rows = input.sheets[entry.key]!;
      if (rows.length > 500) throw const FormatException('export-size');
      expected[entry.key] = [];
      for (final row in rows) {
        final cells = <CellValue?>[];
        final projected = <String, String>{};
        for (final heading in entry.value) {
          final value = row[heading];
          if (value == null || value == '') {
            cells.add(null);
            continue;
          }
          final CellValue cell;
          if (heading == 'expiry date' || heading == 'business date') {
            final date = DateTime.parse(value as String);
            cell = DateCellValue(
              year: date.year,
              month: date.month,
              day: date.day,
            );
          } else if (value is int && _exportNumbers.contains(heading)) {
            if (value.abs() > 999999999999999) {
              throw const FormatException('export-precision');
            }
            cell = IntCellValue(value);
          } else {
            cell = TextCellValue(value.toString());
          }
          final text = _cell(heading, cell, exported: true);
          textBytes += utf8.encode(text).length;
          if (textBytes > _expandedLimit) {
            throw const FormatException('export-size');
          }
          projected[heading] = text;
          cells.add(cell);
        }
        expected[entry.key]!.add(projected);
        sheet.appendRow(cells);
      }
    }
    final bytes = Uint8List.fromList(book.encode()!);
    if (bytes.length > maxBytes) throw const FormatException('export-size');
    final reopened = decode(bytes);
    if (reopened.exportScope !=
            (cafeId: input.cafeId, start: input.start, end: input.end) ||
        jsonEncode(reopened.sheets) != jsonEncode(expected)) {
      throw const FormatException('export-integrity');
    }
    return bytes;
  }

  static bool hasZipSignature(Uint8List bytes) =>
      bytes.length >= 4 &&
      bytes[0] == 0x50 &&
      bytes[1] == 0x4b &&
      bytes[2] == 3 &&
      bytes[3] == 4;

  static DatasetWorkbook decode(Uint8List bytes) {
    if (bytes.length > maxBytes || !hasZipSignature(bytes)) _invalid();
    try {
      final parts = _openZip(bytes);
      final (sheets, normalizeIds) = _validatePackage(parts);
      if (normalizeIds) _normalizeRelationshipIds(parts);
      // Feed Excel Plus only the already checked content. Its ZIP reader
      // receives a bounded store-only archive built from those exact parts.
      final archive = Archive();
      for (final entry in parts.entries) {
        archive.addFile(
          ArchiveFile.noCompress(entry.key, entry.value.length, entry.value),
        );
      }
      final book = Excel.decodeBytes(ZipEncoder().encode(archive));
      if (book.tables.length != sheets.length ||
          !book.tables.keys.every(sheets.containsKey)) {
        _invalid();
      }
      final result = <String, List<Map<String, String>>>{};
      final missingFields = <String>[];
      ({String cafeId, String start, String end})? scope;
      var versionedSheets = 0;
      for (final entry in sheets.entries) {
        final sheet = book.tables[entry.key]!;
        if (_label(entry.key) == 'readme') continue;
        final name = _sheetName(entry.key);
        if (sheet.maxRows > 501 || sheet.maxColumns > 24) _invalid();
        final rows = sheet.rows;
        if (rows.isEmpty || !entry.value.contains(1)) _invalid();
        final header = rows.first;
        final markerIndex = header.indexWhere(
          (cell) =>
              cell?.value is TextCellValue &&
              (cell!.value as TextCellValue).value.toString().startsWith(
                _versionPrefix,
              ),
        );
        final exported = markerIndex >= 0;
        if (exported) {
          final marker = (header[markerIndex]!.value as TextCellValue).value
              .toString();
          final values = jsonDecode(
            utf8.decode(
              base64Url.decode(marker.substring(_versionPrefix.length)),
            ),
          );
          if (values is! List ||
              values.length != 3 ||
              values.any((value) => value is! String)) {
            _invalid();
          }
          final candidate = (
            cafeId: values[0] as String,
            start: values[1] as String,
            end: values[2] as String,
          );
          if (scope != null && scope != candidate) _invalid();
          scope = candidate;
          versionedSheets++;
        }
        if (exported && name != entry.key) _invalid();
        final allowed = (exported ? _exportHeaders : _headers)[name]!;
        final headings = <int, String>{};
        for (final (index, cell) in rows.first.indexed) {
          if (index == markerIndex) continue;
          if (cell?.value case final TextCellValue text) {
            final label = exported
                ? text.value.toString().trim().toLowerCase()
                : _label(text.value.toString());
            if (!exported &&
                name == 'Ingredients' &&
                label == 'low stock threshold') {
              if (headings.containsValue(label)) _invalid();
              headings[index] = label;
              continue;
            }
            final column = exported
                ? label
                : label == 'category'
                ? (name == 'Ingredients'
                      ? 'ingredient category'
                      : 'menu category')
                : _columnAliases[label] ?? label;
            if (!allowed.contains(column) || headings.containsValue(column)) {
              _invalid();
            }
            headings[index] = column;
          } else if (cell?.value != null) {
            _invalid();
          }
        }
        final missing = allowed
            .where(
              (key) =>
                  (exported || !_optional.contains(key)) &&
                  !headings.containsValue(key),
            )
            .toList();
        if (missing.isNotEmpty) {
          if (exported) _invalid();
          missingFields.add('$name: ${missing.join(', ')}');
          continue;
        }
        final data = <Map<String, String>>[];
        for (final number in entry.value.where((number) => number > 1)) {
          if (number > rows.length) _invalid();
          final row = <String, String>{};
          for (final (index, cell) in rows[number - 1].indexed) {
            final value = cell?.value;
            if (value == null) continue;
            final heading = headings[index];
            if (heading == null) _invalid();
            if (heading == 'low stock threshold') continue;
            row[heading] = _cell(heading, value, exported: exported);
          }
          if (row.values.any((value) => value.isNotEmpty)) {
            data.add(Map.unmodifiable(row));
          }
        }
        if (data.isEmpty && !exported && name != 'Sales History') {
          _invalid();
        }
        result[name] = List.unmodifiable(data);
      }
      if (missingFields.isNotEmpty) {
        throw FormatException('xlsx-required-fields', missingFields.join('\n'));
      }
      final menus = result.containsKey('Menus');
      if (scope != null) {
        if (versionedSheets != 4 || sheets.length != 4) _invalid();
        return DatasetWorkbook._(Map.unmodifiable(result), scope);
      }
      if (menus != result.containsKey('Menu Ingredients') ||
          (!menus &&
              !result.containsKey('Ingredients') &&
              (result['Sales History']?.isEmpty ?? true))) {
        _invalid();
      }
      return DatasetWorkbook._(Map.unmodifiable(result), null);
    } on FormatException catch (error) {
      if (error.message == 'xlsx-required-fields') rethrow;
      _invalid();
    } on Exception {
      _invalid();
    } on ArgumentError {
      _invalid();
    } on StateError {
      _invalid();
    }
  }

  static String _cell(
    String heading,
    CellValue value, {
    required bool exported,
  }) {
    final date = heading == 'business date' || heading == 'expiry date';
    final numeric =
        const {
          'quantity',
          'purchase cost',
          'purchase quantity',
          'selling price',
          'quantity per serving',
          'serving yield',
          'unit price',
          'revenue',
        }.contains(heading) ||
        (exported && _exportNumbers.contains(heading));
    final text = switch (value) {
      TextCellValue(:final value) => value.toString(),
      IntCellValue(:final value) when numeric => value.toString(),
      DoubleCellValue(:final value) when numeric && value.isFinite =>
        value.toString(),
      DateCellValue() when date =>
        value.asDateTimeUtc().toIso8601String().split('T').first,
      DateTimeCellValue()
          when date &&
              value.asDateTimeUtc().difference(
                    DateTime.utc(value.year, value.month, value.day),
                  ) ==
                  Duration.zero =>
        value.asDateTimeUtc().toIso8601String().split('T').first,
      _ => _invalid(),
    };
    if (text.length > 4096 ||
        (!exported &&
            (text != text.trim() || RegExp(r'^[=+@-]').hasMatch(text))) ||
        RegExp(
          exported
              ? r'[\x00-\x08\x0b\x0c\x0e-\x1f\x7f\u202a-\u202e\u2066-\u2069]'
              : r'[\x00-\x1f\x7f\u202a-\u202e\u2066-\u2069]',
        ).hasMatch(text)) {
      _invalid();
    }
    return text;
  }

  // Walk both ZIP headers before inflating. Stream each deflated entry through
  // a size-limited sink and verify the real length and CRC.
  static Map<String, Uint8List> _openZip(Uint8List bytes) {
    final view = ByteData.sublistView(bytes);
    int u16(int at) => view.getUint16(at, Endian.little);
    int u32(int at) => view.getUint32(at, Endian.little);
    final end = bytes.length - 22;
    if (end < 0 ||
        u32(end) != 0x06054b50 ||
        u32(end + 4) != 0 ||
        u16(end + 20) != 0 ||
        u16(end + 8) != u16(end + 10)) {
      _invalid();
    }
    final count = u16(end + 10);
    final directory = u32(end + 16);
    if (count < 1 || count > 128 || directory + u32(end + 12) != end) {
      _invalid();
    }
    void extras(int start, int length) {
      final end = start + length;
      for (var at = start; at < end;) {
        if (at + 4 > end) _invalid();
        final kind = u16(at);
        final size = u16(at + 2);
        // ZIP64, encryption and Unicode path overrides are outside this format.
        if (kind == 1 || kind == 0x9901 || kind == 0x7075) _invalid();
        at += size + 4;
        if (at > end) _invalid();
      }
    }

    var offset = directory;
    var total = 0;
    final result = <String, Uint8List>{};
    final spans = <(int, int)>[];
    for (var i = 0; i < count; i++) {
      if (offset + 46 > end || u32(offset) != 0x02014b50) _invalid();
      final flags = u16(offset + 8);
      final method = u16(offset + 10);
      final crc = u32(offset + 16);
      final packed = u32(offset + 20);
      final expanded = u32(offset + 24);
      final nameSize = u16(offset + 28);
      final next = offset + 46 + nameSize + u16(offset + 30) + u16(offset + 32);
      final local = u32(offset + 42);
      if (flags & ~0x80e != 0 ||
          !const {0, 8}.contains(method) ||
          next > end ||
          nameSize == 0 ||
          nameSize > 128 ||
          u16(offset + 34) != 0 ||
          local + 30 > directory ||
          u32(local) != 0x04034b50 ||
          u16(local + 6) != flags ||
          u16(local + 8) != method ||
          u16(local + 26) != nameSize ||
          (total += expanded) > _expandedLimit) {
        _invalid();
      }
      final start = local + 30 + nameSize + u16(local + 28);
      final finish = start + packed;
      if (finish > directory) _invalid();
      extras(offset + 46 + nameSize, u16(offset + 30));
      extras(local + 30 + nameSize, u16(local + 28));
      final name = ascii.decode(
        bytes.sublist(offset + 46, offset + 46 + nameSize),
      );
      if (!_validPart(name) ||
          result.containsKey(name) ||
          ascii.decode(bytes.sublist(local + 30, local + 30 + nameSize)) !=
              name) {
        _invalid();
      }
      var recordEnd = finish;
      if (flags & 8 == 0) {
        if (u32(local + 14) != crc ||
            u32(local + 18) != packed ||
            u32(local + 22) != expanded) {
          _invalid();
        }
      } else {
        if (finish + 12 > directory) _invalid();
        final descriptor = u32(finish) == 0x08074b50 ? finish + 4 : finish;
        recordEnd = descriptor + 12;
        if (recordEnd > directory ||
            u32(descriptor) != crc ||
            u32(descriptor + 4) != packed ||
            u32(descriptor + 8) != expanded) {
          _invalid();
        }
      }
      spans.add((local, recordEnd));
      final input = Uint8List.sublistView(bytes, start, finish);
      final Uint8List content;
      if (method == 0) {
        content = input;
      } else {
        final sink = _WorkbookInflateSink(expanded);
        final decoder = ZLibDecoder(raw: true).startChunkedConversion(sink);
        decoder.add(input);
        decoder.close();
        content = sink.bytes.takeBytes();
      }
      if (content.length != expanded || getCrc32(content) != crc) _invalid();
      result[name] = content;
      offset = next;
    }
    spans.sort((a, b) => a.$1.compareTo(b.$1));
    var cursor = 0;
    for (final span in spans) {
      if (span.$1 != cursor) _invalid();
      cursor = span.$2;
    }
    if (cursor != directory || offset != end) _invalid();
    return result;
  }

  static bool _validPart(String name) =>
      const {
        '[Content_Types].xml',
        '_rels/.rels',
        'docProps/app.xml',
        'docProps/core.xml',
        'xl/workbook.xml',
        'xl/_rels/workbook.xml.rels',
        'xl/styles.xml',
        'xl/sharedStrings.xml',
        'xl/theme/theme1.xml',
      }.contains(name) ||
      RegExp(r'^xl/worksheets/sheet[1-9][0-9]{0,2}\.xml$').hasMatch(name) ||
      _tablePart.hasMatch(name) ||
      _tableRelations.hasMatch(name);

  static (Map<String, Set<int>>, bool) _validatePackage(
    Map<String, Uint8List> parts,
  ) {
    final docs = <String, XmlElement>{};
    for (final entry in parts.entries) {
      final xml = utf8.decode(entry.value);
      if (xml.contains('<!DOCTYPE') || xml.contains('<!ENTITY')) _invalid();
      var depth = 0, count = 0;
      for (final event in parseEvents(
        xml,
        validateNesting: true,
        validateDocument: true,
      )) {
        if (event is XmlStartElementEvent &&
            !event.isSelfClosing &&
            ++depth > 40) {
          _invalid();
        }
        if (event is XmlEndElementEvent) depth--;
        if (++count > 240000) _invalid();
      }
      docs[entry.key] = XmlDocument.parse(xml).rootElement;
    }
    XmlElement root(String part, String name, String namespace) {
      final value = docs[part];
      if (value == null ||
          value.localName != name ||
          value.namespaceUri != namespace) {
        _invalid();
      }
      return value;
    }

    final related = {
      '[Content_Types].xml',
      '_rels/.rels',
      'xl/_rels/workbook.xml.rels',
    };
    Map<String, String> relationships(
      String file,
      Map<String, String> allowed,
      String base,
    ) {
      final ids = <String, String>{};
      for (final rel in root(
        file,
        'Relationships',
        _packageRel,
      ).childElements) {
        final id = rel.getAttribute('Id');
        final target = rel.getAttribute('Target');
        final mode = rel.getAttribute('TargetMode');
        if (rel.namespaceUri != _packageRel ||
            rel.localName != 'Relationship' ||
            id == null ||
            id.isEmpty ||
            target == null ||
            (mode != null && mode != 'Internal')) {
          _invalid();
        }
        final path = target.startsWith('/')
            ? target.substring(1)
            : base == 'xl/worksheets/' && target.startsWith('../tables/')
            ? 'xl/${target.substring(3)}'
            : '$base$target';
        final expected =
            allowed[path] ??
            (base == 'xl/' &&
                    RegExp(
                      r'^xl/worksheets/sheet[1-9][0-9]{0,2}\.xml$',
                    ).hasMatch(path)
                ? '$_officeRel/worksheet'
                : null);
        if (expected == null ||
            expected != rel.getAttribute('Type') ||
            ids.containsKey(id) ||
            !related.add(path) ||
            !parts.containsKey(path)) {
          _invalid();
        }
        ids[id] = path;
      }
      return ids;
    }

    final main = relationships('_rels/.rels', {
      'xl/workbook.xml': '$_officeRel/officeDocument',
      'docProps/app.xml': '$_officeRel/extended-properties',
      'docProps/core.xml': '$_packageRel/metadata/core-properties',
    }, '');
    if (!main.containsValue('xl/workbook.xml')) _invalid();
    final rels = relationships('xl/_rels/workbook.xml.rels', {
      'xl/styles.xml': '$_officeRel/styles',
      'xl/sharedStrings.xml': '$_officeRel/sharedStrings',
      'xl/theme/theme1.xml': '$_officeRel/theme',
    }, 'xl/');
    final typeRoot = root('[Content_Types].xml', 'Types', _contentNs);
    final overrides = <String>{};
    final defaults = <String>{};
    for (final value in typeRoot.childElements) {
      if (value.namespaceUri != _contentNs) _invalid();
      final content = value.getAttribute('ContentType');
      if (value.localName == 'Default') {
        final suffix = value.getAttribute('Extension');
        if ((suffix == 'xml' &&
                const {
                  'application/xml',
                  '${_spreadsheet}sheet.main+xml',
                }.contains(content)) ||
            (suffix == 'rels' &&
                content == '${_package}package.relationships+xml')) {
          if (!defaults.add(suffix!)) _invalid();
          continue;
        }
        _invalid();
      }
      final name = value.getAttribute('PartName');
      if (value.localName != 'Override' ||
          name == null ||
          !name.startsWith('/')) {
        _invalid();
      }
      final path = name.substring(1);
      final String expected = switch (path) {
        'xl/workbook.xml' => '${_spreadsheet}sheet.main+xml',
        'xl/styles.xml' => '${_spreadsheet}styles+xml',
        'xl/sharedStrings.xml' => '${_spreadsheet}sharedStrings+xml',
        'xl/theme/theme1.xml' => '${_package}officedocument.theme+xml',
        'docProps/core.xml' => '${_package}package.core-properties+xml',
        'docProps/app.xml' =>
          '${_package}officedocument.extended-properties+xml',
        _ when _tablePart.hasMatch(path) => '${_spreadsheet}table+xml',
        _ when path.startsWith('xl/worksheets/') =>
          '${_spreadsheet}worksheet+xml',
        _ => _invalid(),
      };
      if (content != expected ||
          !parts.containsKey(path) ||
          !overrides.add(path)) {
        _invalid();
      }
    }
    if (!related
        .where((name) => name.endsWith('.xml') && name != '[Content_Types].xml')
        .every(
          (name) =>
              overrides.contains(name) ||
              (name == 'xl/workbook.xml' &&
                  typeRoot.childElements.any(
                    (entry) =>
                        entry.localName == 'Default' &&
                        entry.getAttribute('Extension') == 'xml' &&
                        entry.getAttribute('ContentType') ==
                            '${_spreadsheet}sheet.main+xml',
                  )),
        )) {
      _invalid();
    }
    final book = root('xl/workbook.xml', 'workbook', _sheetNs);
    final elements = book
        .findElements('sheets', namespaceUri: _sheetNs)
        .single
        .childElements
        .toList();
    if (elements.isEmpty || elements.length > 4) _invalid();
    final sharedStrings = docs.containsKey('xl/sharedStrings.xml')
        ? root(
            'xl/sharedStrings.xml',
            'sst',
            _sheetNs,
          ).findElements('si', namespaceUri: _sheetNs).length
        : 0;
    final result = <String, Set<int>>{};
    final paths = <String>{};
    final sheetIds = <String>{};
    final names = <String>{};
    final tableNodes = <XmlElement>{};
    var normalizedCells = false;
    for (final element in elements) {
      final name = element.getAttribute('name');
      final canonical = _sheetName(name ?? '');
      final id = element.getAttribute('sheetId');
      final path = rels[element.getAttribute('id', namespaceUri: _officeRel)];
      if (element.namespaceUri != _sheetNs ||
          element.localName != 'sheet' ||
          (!_headers.containsKey(canonical) && _label(canonical) != 'readme') ||
          !names.add(_label(canonical)) ||
          id == null ||
          !sheetIds.add(id) ||
          path == null ||
          !path.startsWith('xl/worksheets/') ||
          !paths.add(path) ||
          !const {null, 'visible'}.contains(element.getAttribute('state'))) {
        _invalid();
      }
      final sheet = root(path, 'worksheet', _sheetNs);
      final tables = sheet.findElements('tableParts', namespaceUri: _sheetNs);
      if (tables.isNotEmpty) {
        final node = tables.single;
        final links = node.childElements.toList();
        final relationPath = 'xl/worksheets/_rels/${path.split('/').last}.rels';
        if (links.isEmpty ||
            int.tryParse(node.getAttribute('count') ?? '') != links.length ||
            !related.add(relationPath)) {
          _invalid();
        }
        final tableLinks = relationships(relationPath, {
          for (final part in parts.keys.where(_tablePart.hasMatch))
            part: '$_officeRel/table',
        }, 'xl/worksheets/');
        final seen = <String>{};
        for (final link in links) {
          final target =
              tableLinks[link.getAttribute('id', namespaceUri: _officeRel)];
          if (link.localName != 'tablePart' ||
              link.namespaceUri != _sheetNs ||
              target == null ||
              !seen.add(target) ||
              !overrides.contains(target)) {
            _invalid();
          }
          root(target, 'table', _sheetNs);
        }
        if (seen.length != tableLinks.length) _invalid();
        tableNodes.add(node);
      }
      final rows = <int>{};
      for (final row
          in sheet
              .findElements('sheetData', namespaceUri: _sheetNs)
              .single
              .childElements) {
        final index = int.tryParse(row.getAttribute('r') ?? '');
        if (row.localName != 'row' ||
            row.namespaceUri != _sheetNs ||
            index == null ||
            index < 1 ||
            index > 501 ||
            !rows.add(index)) {
          _invalid();
        }
        final refs = <String>{};
        for (final cell in row.childElements) {
          final ref = cell.getAttribute('r');
          final match = RegExp(
            r'^([A-X])([1-9][0-9]{0,2})$',
          ).firstMatch(ref ?? '');
          if (cell.localName != 'c' ||
              cell.namespaceUri != _sheetNs ||
              match == null ||
              int.parse(match[2]!) != index ||
              !refs.add(ref!) ||
              !const {
                null,
                'n',
                's',
                'inlineStr',
                'str',
                'd',
              }.contains(cell.getAttribute('t')) ||
              cell.innerText.length > 4096) {
            _invalid();
          }
          final type = cell.getAttribute('t') ?? 'n';
          final payload = cell.childElements.toList();
          if (payload.length > 1 ||
              payload.any(
                (part) =>
                    part.namespaceUri != _sheetNs ||
                    part.localName != (type == 'inlineStr' ? 'is' : 'v'),
              )) {
            _invalid();
          }
          if (payload.isEmpty) {
            if (type != 'n') _invalid();
            continue;
          }
          final raw = payload.single.innerText;
          if (type == 'str') {
            if (payload.single.childElements.isNotEmpty) _invalid();
            cell.setAttribute('t', 'inlineStr');
            cell.children
              ..clear()
              ..add(
                XmlElement(XmlName.parts('is', prefix: cell.name.prefix), [], [
                  XmlElement(XmlName.parts('t', prefix: cell.name.prefix), [], [
                    XmlText(raw),
                  ]),
                ]),
              );
            normalizedCells = true;
          }
          if (type == 's') {
            final index = int.tryParse(raw);
            if (index == null || index < 0 || index >= sharedStrings) {
              _invalid();
            }
          }
          if (type == 'n' &&
              (!RegExp(
                    r'^-?[0-9]+(?:\.[0-9]+)?(?:[Ee][+-]?[0-9]+)?$',
                  ).hasMatch(raw) ||
                  !(double.tryParse(raw)?.isFinite ?? false))) {
            _invalid();
          }
          if (type == 'd') {
            final parsed = DateTime.tryParse(raw);
            if (!RegExp(
                  r'^\d{4}-\d{2}-\d{2}(?:T00:00:00(?:\.0+)?Z?)?$',
                ).hasMatch(raw) ||
                parsed == null ||
                parsed.toIso8601String().substring(0, 10) !=
                    raw.substring(0, 10)) {
              _invalid();
            }
          }
        }
      }
      result[name!] = rows;
    }
    if (paths.length !=
            rels.values
                .where((path) => path.startsWith('xl/worksheets/'))
                .length ||
        related.length != parts.length) {
      _invalid();
    }
    for (final node in docs.values) {
      for (final child in [node, ...node.descendants.whereType<XmlElement>()]) {
        if (const {
              'f',
              'formula',
              'definedName',
              'externalReference',
              'externalReferences',
              'hyperlink',
              'hyperlinks',
              'oleObject',
              'drawing',
              'legacyDrawing',
              'calculatedColumnFormula',
              'totalsRowFormula',
              'mergeCell',
              'dataValidation',
              'conditionalFormatting',
            }.contains(child.localName) ||
            (child.localName == 'tableParts' && !tableNodes.contains(child))) {
          _invalid();
        }
        if (child.namespaceUri == _sheetNs &&
            child.localName == 'si' &&
            child.innerText.length > 4096) {
          _invalid();
        }
      }
    }
    if (normalizedCells) {
      for (final path in paths) {
        parts[path] = Uint8List.fromList(
          utf8.encode(docs[path]!.toXmlString()),
        );
      }
    }
    return (
      result,
      rels.keys.any((id) => !RegExp(r'^rId[1-9][0-9]{0,5}$').hasMatch(id)),
    );
  }

  // Excel Plus allocates a missing style or shared-string relationship using
  // numeric rId values. OOXML also allows other IDs, so adapt the validated
  // in-memory package before decoding. Source workbook bytes are untouched.
  static void _normalizeRelationshipIds(Map<String, Uint8List> parts) {
    const relationsPath = 'xl/_rels/workbook.xml.rels';
    const bookPath = 'xl/workbook.xml';
    final relations = XmlDocument.parse(utf8.decode(parts[relationsPath]!));
    final book = XmlDocument.parse(utf8.decode(parts[bookPath]!));
    final ids = <String, String>{};
    for (final (index, rel) in relations.rootElement.childElements.indexed) {
      final id = 'rId${index + 1}';
      ids[rel.getAttribute('Id')!] = id;
      rel.setAttribute('Id', id);
    }
    for (final sheet in book.findAllElements('sheet', namespaceUri: _sheetNs)) {
      final attribute = sheet.getAttributeNode('id', namespaceUri: _officeRel)!;
      attribute.value = ids[attribute.value]!;
    }
    parts[relationsPath] = Uint8List.fromList(
      utf8.encode(relations.toXmlString()),
    );
    parts[bookPath] = Uint8List.fromList(utf8.encode(book.toXmlString()));
  }
}

Never _invalid() => throw const FormatException('xlsx');

class _WorkbookInflateSink implements Sink<List<int>> {
  _WorkbookInflateSink(this.limit);
  final int limit;
  final bytes = BytesBuilder(copy: false);

  @override
  void add(List<int> data) {
    if (data.length > limit - bytes.length) _invalid();
    bytes.add(data);
  }

  @override
  void close() {}
}
