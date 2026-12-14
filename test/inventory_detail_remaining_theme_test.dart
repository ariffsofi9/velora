import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/core/theme/app_tokens.dart';
import 'package:velora/screens/inventory/widgets_inventory/item_detail_action_button.dart';
import 'package:velora/screens/inventory/widgets_inventory/item_detail_info_card.dart';

void main() {
  double contrast(Color a, Color b) {
    final x = a.computeLuminance();
    final y = b.computeLuminance();
    return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
  }

  for (final brightness in Brightness.values) {
    final theme = ThemeData(brightness: brightness);
    final colors = theme.colorScheme;
    final dark = brightness == Brightness.dark;
    final surface = dark ? colors.surfaceContainer : const Color(0xFFF6F6F7);

    testWidgets(
      'detail information uses readable ${brightness.name} surfaces',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: const Scaffold(
              body: ItemDetailInfoCard(
                rows: [
                  ItemDetailInfoRow(label: 'Quantity', value: '4 kg'),
                  ItemDetailInfoRow(label: 'Stock Status', value: 'Low Stock'),
                ],
              ),
            ),
          ),
        );

        final card = tester.widget<Container>(
          find
              .descendant(
                of: find.byType(ItemDetailInfoCard),
                matching: find.byType(Container),
              )
              .first,
        );

        expect((card.decoration! as BoxDecoration).color, surface);

        final label = tester.widget<Text>(find.text('Quantity')).style!.color!;

        final value = tester.widget<Text>(find.text('4 kg')).style!.color!;

        expect(label, colors.onSurfaceVariant);
        expect(value, colors.onSurface);
        expect(contrast(label, surface), greaterThanOrEqualTo(4.5));
        expect(contrast(value, surface), greaterThanOrEqualTo(4.5));
      },
    );

    testWidgets(
      'stock and edit actions remain readable and tappable in ${brightness.name}',
      (tester) async {
        final tapped = <String>[];

        final actions = [
          (
            'Stock In',
            Icons.add_circle_outline,
            AppColors.success,
            dark ? AppDarkColors.success : AppColors.success,
          ),
          (
            'Stock Out',
            Icons.remove_circle_outline,
            AppColors.warning,
            dark ? AppDarkColors.warning : AppColors.warning,
          ),
          ('Edit Item', Icons.edit_outlined, AppColors.primary, colors.primary),
        ];

        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: Row(
                children: [
                  for (final action in actions)
                    Expanded(
                      child: ItemDetailActionButton(
                        label: action.$1,
                        icon: action.$2,
                        color: action.$3,
                        onTap: () => tapped.add(action.$1),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );

        for (final action in actions) {
          final button = find.widgetWithText(ItemDetailActionButton, action.$1);

          final material = tester.widget<Material>(
            find.descendant(of: button, matching: find.byType(Material)).first,
          );

          expect(material.color, surface);

          final textColor = tester
              .widget<Text>(find.text(action.$1))
              .style!
              .color!;

          expect(textColor, colors.onSurface);
          expect(contrast(textColor, surface), greaterThanOrEqualTo(4.5));

          final icon = tester.widget<Icon>(find.byIcon(action.$2));

          expect(icon.color, action.$4);

          expect(contrast(icon.color!, surface), greaterThanOrEqualTo(3));

          await tester.tap(find.text(action.$1));
          await tester.pump();
        }

        expect(tapped, ['Stock In', 'Stock Out', 'Edit Item']);
      },
    );
  }
}
