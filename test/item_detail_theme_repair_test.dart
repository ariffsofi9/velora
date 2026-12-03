import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/core/theme/app_tokens.dart';
import 'package:velora/screens/inventory/widgets_inventory/item_detail_hero.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'expired tip has safe wording and contrast in ${brightness.name}',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: const Scaffold(
              body: ItemDetailTipsCard(
                expiryText: 'Expired 3 days ago',
                expiryColor: AppColors.danger,
              ),
            ),
          ),
        );
        final tip = find.textContaining('Do not use expired ingredients');
        expect(tip, findsOneWidget);
        final widget = tester.widget<Text>(tip);
        final card = tester.widget<Container>(
          find.descendant(
            of: find.byType(ItemDetailTipsCard),
            matching: find.byType(Container),
          ),
        );
        final bg = (card.decoration! as BoxDecoration).color!;
        final fg = widget.style!.color!;
        final dark = brightness == Brightness.dark;
        expect(bg, dark ? AppDarkColors.errorSurface : AppColors.dangerSurface);
        expect(fg, dark ? AppDarkColors.error : AppColors.danger);
        final a = fg.computeLuminance();
        final b = bg.computeLuminance();
        final ratio = a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
        expect(ratio, greaterThanOrEqualTo(4.5));
      },
    );
  }
  testWidgets('other expiry states show cautious advice', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ItemDetailTipsCard(
            expiryText: 'Expires in 2 days',
            expiryColor: AppColors.warning,
          ),
        ),
      ),
    );
    expect(
      find.textContaining('Prioritize safe near-expiry ingredients'),
      findsOneWidget,
    );
    expect(find.textContaining('Do not use expired ingredients'), findsNothing);
  });
}
