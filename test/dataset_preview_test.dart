import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:velora/logic/dataset_preview.dart';
import 'package:velora/models/inventory_item.dart';

InventoryItem stock(String id, String name, String unit, int quantity) =>
    InventoryItem(
      id: id,
      name: name,
      category: 'Dairy',
      quantity: quantity,
      unit: unit,
      expiryDate: DateTime.utc(2030, 1, 1),
      createdAt: DateTime.utc(2026),
      imageUrl: '',
    );

DatasetPreview read(
  String data, {
  List<InventoryItem> inventory = const [],
  List<({String name, int priceSen, String? priceBasis})> menus = const [],
}) => DatasetPreview.read(
  Uint8List.fromList(utf8.encode(data)),
  inventory: inventory,
  menus: menus,
);

void main() {
  test(
    'equivalent stock quantities are duplicates without a quantity conflict',
    () {
      final data = read(
        'ingredient,category,quantity,unit,expiry date\n'
        'Milk,Dairy,1,L,2030-01-01\n'
        'milk,dairy,1000,ml,2030-01-01\n',
      );
      expect(data.rows.map((row) => row.issues), [
        {ImportIssue.duplicate},
        {ImportIssue.duplicate},
      ]);
    },
  );

  test('quoted CSV supports BOM, commas, escaped quotes and multiline cells', () {
    final result = read(
      '\uFEFFingredient_name,category,stock_quantity,stock_unit,expiry_date,notes\r\n'
      '"Milk, ""Fresh""",Dairy,0.5,L,2030-02-28,"line one\r\nline two"\r\n'
      'Flour,Other,1,kg,2030-01-01,',
    );
    expect(result.mapping.last, isNull);
    expect(result.rows.map((row) => row.number), [2, 4]);
    expect(result.rows.first.values[ImportField.ingredient], 'Milk, "Fresh"');
    expect(result.rows.every((row) => row.valid), isTrue);
  });

  test(
    'rejects invalid UTF-8, malformed quotes, duplicate headings and changing width',
    () {
      for (final csv in [
        'ingredient,name\n"Milk,Flour',
        'ingredient,ingredient name\nMilk,Milk',
        'ingredient,quantity\nMilk',
        'ingredient,quantity\n"Milk"x,1',
        'ingredient,quantity\nMilk,1\u0000',
      ]) {
        expect(() => read(csv), throwsFormatException, reason: csv);
      }
      expect(
        () => DatasetPreview.read(
          Uint8List.fromList([255, 255]),
          inventory: [],
          menus: [],
        ),
        throwsFormatException,
      );
    },
  );

  test('bounds bytes, lines, columns and field size', () {
    expect(
      () => DatasetPreview.read(
        Uint8List(DatasetPreview.maxBytes + 1),
        inventory: [],
        menus: [],
      ),
      throwsFormatException,
    );
    expect(
      () => read('ingredient\n${List.filled(501, 'Milk\n').join()}'),
      throwsFormatException,
    );
    expect(
      () => read('ingredient,${List.filled(24, 'x').join(',')}\nMilk'),
      throwsFormatException,
    );
    expect(
      () => read('ingredient\n${List.filled(4097, 'x').join()}'),
      throwsFormatException,
    );
  });

  test(
    'bilingual mixed file maps explicit requirements to a compatible dataset ingredient',
    () {
      final result = read(
        'Jenis,Nama,Kategori,Kuantiti stok,Unit stok,Tarikh luput,Kos belian,Kuantiti belian,Unit belian,Keperluan bahan,Jumlah hidangan,Harga jualan,Asas harga\n'
        'Bahan,Susu,Tenusu,1,L,2030-01-01,7.00,1,L,,,,\n'
        'Menu,Latte,Minuman,,,,,,,Susu:200:ml,2,6.50,Setiap hidangan\n',
      );
      expect(result.rows.map((row) => row.kind), [
        ImportKind.ingredient,
        ImportKind.menu,
      ]);
      expect(result.rows.every((row) => row.valid && !row.review), isTrue);
    },
  );

  test(
    'existing matches distinguish ambiguous identity, conflicting amount and units',
    () {
      final result = read(
        'ingredient,category,quantity,unit,expiry date\n'
        'Milk,Dairy,900,ml,2030-01-01\n'
        'Flour,Other,1,L,2030-01-01\n'
        'Egg,Other,1,pcs,2030-01-01\n',
        inventory: [
          stock('one', 'Milk', 'L', 1),
          stock('two', 'Flour', 'kg', 1),
          stock('three', 'Egg', 'pcs', 10),
          stock('four', 'egg', 'pcs', 10),
        ],
      );
      expect(result.rows.every((row) => row.existing), isTrue);
      expect(result.rows[0].issues, {ImportIssue.conflict});
      expect(result.rows[1].issues, {ImportIssue.incompatible});
      expect(result.rows[2].issues, {ImportIssue.ambiguous});
    },
  );

  test(
    'duplicate ingredient rows and dangling or incompatible links require review',
    () {
      final result = read(
        'ingredient name,menu name,category,quantity,unit,expiry date,ingredients,servings,price\n'
        'Milk,,Dairy,1,L,2030-01-01,,,\n'
        'milk,,Dairy,2,L,2030-01-01,,,\n'
        ',Latte,Beverage,,,,Milk:200:ml;Sugar:5:g;Flour:1:L,2,6\n',
        inventory: [stock('one', 'Flour', 'kg', 1)],
      );
      expect(
        result.rows[0].issues,
        containsAll([ImportIssue.duplicate, ImportIssue.conflict]),
      );
      expect(
        result.rows[2].issues,
        containsAll([
          ImportIssue.ambiguous,
          ImportIssue.unresolved,
          ImportIssue.incompatible,
          ImportIssue.unconfirmed,
        ]),
      );
    },
  );

  test(
    'cost remains optional and an unconfirmed menu price stays under review',
    () {
      final result = read(
        'ingredient name,menu name,category,quantity,unit,expiry date,purchase cost,purchase quantity,purchase unit,ingredients,servings,price\n'
        'Milk,,Dairy,1,L,2030-01-01,,,,,,\n'
        'Flour,,Other,1,kg,2030-01-01,0.00,1,kg,,,\n'
        'Egg,,Other,1,pcs,2030-01-01,2,1,L,,,\n'
        ',Latte,Unclassified,,,,,,,Milk:200:ml,2,8.00\n',
        menus: [(name: 'Latte', priceSen: 700, priceBasis: 'per_serving')],
      );
      expect(result.rows[0].issues, isEmpty);
      expect(result.rows[1].issues, isEmpty);
      expect(result.rows[2].issues, {ImportIssue.incompatible});
      expect(result.rows.last.existing, isTrue);
      expect(result.rows.last.issues, {
        ImportIssue.unconfirmed,
        ImportIssue.conflict,
      });
    },
  );

  test(
    'invalid calendar dates, missing values and spreadsheet expressions fail closed',
    () {
      final result = read(
        'ingredient,category,quantity,unit,expiry date,notes\n'
        'Milk,Dairy,1,L,2030-02-30,invalid date\n'
        'Flour,Other,1,kg,,missing expiry\n'
        'Egg,Other,1,pcs,2030-01-01,"=HYPERLINK(""https://example.invalid"")"\n',
      );
      expect(result.rows[0].issues, {ImportIssue.invalid});
      expect(result.rows[1].issues, {ImportIssue.missing});
      expect(result.rows[2].issues, {ImportIssue.unsafe});
      expect(result.rows.every((row) => !row.valid), isTrue);
    },
  );
}
