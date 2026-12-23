import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ishtopchi/common/widgets/ishtopchi_logo.dart';
import 'package:ishtopchi/common/widgets/social_links.dart';
import 'package:ishtopchi/modules/main/widgets/home_spotlight.dart';

void main() {
  for (final width in [320, 360, 390, 768]) {
    testWidgets('Social targets and premium logo at $width', (tester) async {
      await tester.binding.setSurfaceSize(Size(width.toDouble(), 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final urls = <String>[];
      for (final scale in [1.0, 1.5]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MediaQuery(
                data: MediaQueryData(
                  size: Size(width.toDouble(), 1000),
                  textScaler: TextScaler.linear(scale),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      HomeSpotlight(map: () {}, ai: () {}),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: SocialLinks(open: urls.add),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(IshtopchiLogo), findsOneWidget);
        for (final label in ['Telegram', 'Instagram']) {
          final button = find.descendant(
            of: find.byType(SocialLinks),
            matching: find.text(label),
          );
          await tester.ensureVisible(button);
          await tester.tap(button);
        }
        expect(urls, [
          'https://t.me/ishtopchi',
          'https://instagram.com/ishtopchi',
        ]);
        urls.clear();
        expect(tester.takeException(), isNull);
      }
    });
  }
}
