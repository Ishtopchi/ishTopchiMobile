import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ishtopchi/common/widgets/premium_components.dart';
import 'package:ishtopchi/config/theme/app_theme.dart';

void main() {
  testWidgets('asosiy tugma ishlaydi, yuklanishda qayta bosilmaydi', (
    tester,
  ) async {
    var presses = 0;
    Future<void> pump(bool loading) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Center(
            child: PremiumButton(
              label: 'Ariza yuborish',
              onPressed: () => presses++,
              loading: loading,
            ),
          ),
        ),
      ),
    );

    await pump(false);
    await tester.tap(find.text('Ariza yuborish'));
    expect(presses, 1);
    await pump(true);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(PremiumButton));
    expect(presses, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ikonali saqlash tugmasi yetarli bosish maydoniga ega', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(
          body: Center(
            child: PremiumButton(
              label: 'Saqlash',
              kind: PremiumButtonKind.save,
              iconOnly: true,
              onPressed: null,
            ),
          ),
        ),
      ),
    );
    final size = tester.getSize(find.byType(PremiumButton));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
    expect(tester.takeException(), isNull);
  });
}
